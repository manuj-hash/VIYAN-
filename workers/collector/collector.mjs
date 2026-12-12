import { createHash } from "node:crypto";
import { lookup } from "node:dns/promises";
import { isIP } from "node:net";
import { parseFeedEntries } from "./feed-adapter.mjs";
import { discoverDirectoryTree } from "./directory-discovery.mjs";

const SUPABASE_URL = process.env.VIYAN_SUPABASE_URL;
const SERVICE_KEY = process.env.VIYAN_SUPABASE_SERVICE_ROLE_KEY;
const ACK = process.env.VIYAN_COLLECTION_ACKNOWLEDGED === "true";
const ALLOWED_HOSTS = (process.env.VIYAN_ALLOWED_SOURCE_HOSTS || "").split(",").map(x => x.trim().toLowerCase()).filter(Boolean);
const USER_AGENT = process.env.VIYAN_COLLECTOR_USER_AGENT || "ViyanOpportunityCollector/0.1 (+contact: configure-operator-contact)";
const MAX_BYTES = Number(process.env.VIYAN_MAX_DOWNLOAD_BYTES || 5 * 1024 * 1024);
const MAX_TEXT = 80_000;
if (!Number.isSafeInteger(MAX_BYTES) || MAX_BYTES < 1024 || MAX_BYTES > 20 * 1024 * 1024) throw new Error("VIYAN_MAX_DOWNLOAD_BYTES must be between 1 KB and 20 MB.");

if (!SUPABASE_URL || !SERVICE_KEY) throw new Error("Set VIYAN_SUPABASE_URL and VIYAN_SUPABASE_SERVICE_ROLE_KEY in the worker environment.");
if (!ACK) throw new Error("Collection is disabled. Review each source's terms/access notes and set VIYAN_COLLECTION_ACKNOWLEDGED=true only after authorization.");
if (ALLOWED_HOSTS.length === 0) throw new Error("Set VIYAN_ALLOWED_SOURCE_HOSTS to an explicit comma-separated allowlist of reviewed public hostnames.");

const base = SUPABASE_URL.replace(/\/$/, "");
const headers = { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, "Content-Type": "application/json" };

async function db(path, init = {}) {
  const response = await fetch(`${base}/rest/v1/${path}`, { ...init, headers: { ...headers, ...(init.headers || {}) } });
  const body = response.status === 204 ? null : await response.text();
  if (!response.ok) throw new Error(`Supabase ${response.status}: ${body?.slice(0, 800)}`);
  return body ? JSON.parse(body) : null;
}
async function uploadPrivateObject(path, body, contentType) {
  const safePath = path.split("/").map(encodeURIComponent).join("/");
  const response = await fetch(`${base}/storage/v1/object/source-originals/${safePath}`, {
    method: "POST",
    headers: { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, "Content-Type": contentType, "x-upsert": "true" },
    body
  });
  if (!response.ok) throw new Error(`Storage upload ${response.status}: ${(await response.text()).slice(0, 500)}`);
  return path;
}

async function readBounded(response, limit) {
  if (!response.body) throw new Error("Response body is unavailable.");
  const reader = response.body.getReader();
  const chunks = []; let total = 0;
  try {
    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      total += value.byteLength;
      if (total > limit) { await reader.cancel(); throw new Error("Downloaded content exceeds configured size limit."); }
      chunks.push(value);
    }
  } finally { reader.releaseLock(); }
  const output = new Uint8Array(total); let offset = 0;
  for (const chunk of chunks) { output.set(chunk, offset); offset += chunk.byteLength; }
  return output;
}
function sha(text) { return createHash("sha256").update(text).digest("hex"); }
function htmlText(html) {
  return html.replace(/<script\b[^>]*>[\s\S]*?<\/script>/gi, " ")
    .replace(/<style\b[^>]*>[\s\S]*?<\/style>/gi, " ")
    .replace(/<noscript\b[^>]*>[\s\S]*?<\/noscript>/gi, " ")
    .replace(/<(br|\/p|\/div|\/li|\/h[1-6]|\/tr)>/gi, "\n")
    .replace(/<[^>]+>/g, " ").replace(/&nbsp;/g, " ").replace(/&amp;/g, "&")
    .replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, '"')
    .replace(/&#39;/g, "'").replace(/[ \t]+/g, " ").replace(/\n\s+/g, "\n").trim();
}

function isPrivateAddress(address) {
  const family = isIP(address);
  if (family === 4) {
    const octets = address.split(".").map(Number);
    const [a,b] = octets;
    return a === 0 || a === 10 || a === 127 || (a === 169 && b === 254) ||
      (a === 172 && b >= 16 && b <= 31) || (a === 192 && b === 168) ||
      (a === 100 && b >= 64 && b <= 127) || (a === 192 && b === 0) ||
      (a === 198 && (b === 18 || b === 19)) || a >= 224;
  }
  if (family === 6) {
    const value = address.toLowerCase().split("%")[0];
    if (value.startsWith("::ffff:")) return isPrivateAddress(value.slice(7));
    return value === "::" || value === "::1" || value.startsWith("fc") ||
      value.startsWith("fd") || value.startsWith("fe8") || value.startsWith("fe9") ||
      value.startsWith("fea") || value.startsWith("feb") || value.startsWith("ff");
  }
  return true;
}
async function assertPublicHost(hostname) {
  if (isIP(hostname)) {
    if (isPrivateAddress(hostname)) throw new Error("Private, loopback or reserved IP targets are blocked.");
    return;
  }
  const records = await lookup(hostname, { all: true, verbatim: true });
  if (!records.length || records.some(record => isPrivateAddress(record.address))) {
    throw new Error("Source hostname resolves to a private, loopback or reserved address.");
  }
}

async function robotsAllows(url) {
  const u = new URL(url);
  const robots = `${u.origin}/robots.txt`;
  let response;
  try {
    response = await fetch(robots, { headers: { "User-Agent": USER_AGENT }, redirect: "error", signal: AbortSignal.timeout(12_000) });
  } catch { return false; }
  if (response.status === 404) return true;
  if (!response.ok) return false;
  const robotsText = await (async () => {
    const bytes = await readBounded(response, 512 * 1024);
    return new TextDecoder().decode(bytes);
  })();
  const groups = [];
  let group = null;
  for (const raw of robotsText.split(/\r?\n/)) {
    const line = raw.replace(/#.*/, "").trim();
    if (!line) { group = null; continue; }
    const i = line.indexOf(":");
    if (i < 0) continue;
    const key = line.slice(0, i).trim().toLowerCase();
    const value = line.slice(i + 1).trim();
    if (key === "user-agent") {
      if (!group || group.hasRules) { group = { agents: [], rules: [], hasRules: false }; groups.push(group); }
      group.agents.push(value.toLowerCase());
    } else if (group && ["allow","disallow"].includes(key)) {
      group.rules.push({ allow: key === "allow", value });
      group.hasRules = true;
    }
  }
  const agent = USER_AGENT.toLowerCase();
  const matching = groups.filter(g => g.agents.some(a => a === "*" || (a && agent.includes(a))));
  if (!matching.length) return true;
  const rules = matching.flatMap(g => g.rules).filter(r => r.value);
  const path = u.pathname + u.search;
  const matches = rules.filter(r => {
    const escaped = r.value.replace(/[.+?^${}()|[\]\\]/g, "\\$&").replace(/\*/g, ".*");
    const terminal = escaped.endsWith("$") ? escaped.slice(0,-1) + "$" : escaped + ".*";
    try { return new RegExp("^" + terminal).test(path); } catch { return false; }
  }).sort((a,b) => b.value.length-a.value.length || Number(b.allow)-Number(a.allow));
  return matches.length === 0 || matches[0].allow;
}
async function recordFailure(endpoint, message) {
  const retryCount = (Number(endpoint.retry_count) || 0) + 1;
  const delayMinutes = Math.min(24 * 60, 15 * (2 ** Math.min(retryCount - 1, 7)));
  const now = new Date();
  await db("collection_failures", { method: "POST", headers: { Prefer: "return=minimal" }, body: JSON.stringify({ endpoint_id: endpoint.id, failure_type: "collector", message: message.slice(0, 1000) }) });
  await db(`source_endpoints?id=eq.${endpoint.id}`, {
    method: "PATCH", headers: { Prefer: "return=minimal" },
    body: JSON.stringify({
      retry_count: retryCount,
      last_error: message.slice(0, 1000),
      last_error_at: now.toISOString(),
      last_checked_at: now.toISOString(),
      next_check_at: new Date(now.getTime() + delayMinutes * 60_000).toISOString()
    })
  });
}
async function collectFeedItems(endpoint, entries, buffer, mime, response) {
  if (!entries.length) throw new Error("Feed was reachable but contained no supported RSS, Atom or JSON Feed entries.");
  const feedDigest = sha(buffer);
  const feedExtension = /json/i.test(mime) ? "json" : "xml";
  const feedPath = `${endpoint.source_id}/feeds/${feedDigest}.${feedExtension}`;
  await uploadPrivateObject(feedPath, buffer, mime);
  const results = [];
  for (const item of entries.slice(0, 100)) {
    const title = String(item.title || "").trim().slice(0, 500);
    const summary = String(item.summary || "").trim().slice(0, MAX_TEXT);
    const itemLink = /^https?:\/\//i.test(item.link || "") ? item.link : "";
    const canonicalUrl = itemLink || `${endpoint.endpoint_url}#feed-item=${encodeURIComponent(item.id || title)}`;
    const excerpt = [title, summary].filter(Boolean).join("\n").slice(0, MAX_TEXT);
    const itemHash = sha(`${canonicalUrl}\n${title}\n${summary}`);
    const parsedDate = item.published ? new Date(item.published) : null;
    const publishedOn = parsedDate && !Number.isNaN(parsedDate.getTime()) ? parsedDate.toISOString().slice(0, 10) : null;
    const inserted = await db("source_documents?on_conflict=source_id,canonical_url,content_hash", {
      method: "POST",
      headers: { Prefer: "resolution=ignore-duplicates,return=representation" },
      body: JSON.stringify({
        source_id: endpoint.source_id,
        endpoint_id: endpoint.id,
        canonical_url: canonicalUrl,
        title,
        content_hash: itemHash,
        mime_type: "application/vnd.viyan.feed-entry+json",
        published_on: publishedOn,
        extraction_status: "text_extracted",
        metadata: {
          collector_version: "0.3.0",
          feed_url: endpoint.endpoint_url,
          feed_item_id: String(item.id || "").slice(0, 1000),
          source_entry_url: itemLink || null,
          feed_format: feedExtension === "json" ? "json_feed" : "rss_or_atom",
          raw_storage_path: feedPath,
          text_excerpt: excerpt,
          text_truncated: (title.length + summary.length) > MAX_TEXT
        }
      })
    });
    const doc = inserted?.[0];
    if (!doc?.id) continue;
    const textPath = `${endpoint.source_id}/entries/${itemHash}.txt`;
    await uploadPrivateObject(textPath, new TextEncoder().encode(excerpt), "text/plain");
    await db(`source_documents?id=eq.${doc.id}`, {
      method: "PATCH", headers: { Prefer: "return=minimal" },
      body: JSON.stringify({ extracted_text_location: textPath })
    });
    await db("collection_jobs", {
      method: "POST", headers: { Prefer: "return=minimal" },
      body: JSON.stringify({
        source_document_id: doc.id,
        job_type: "classify_document",
        status: "queued",
        payload: { document_id: doc.id, source_id: endpoint.source_id, feed_url: endpoint.endpoint_url }
      })
    });
    results.push({ document_id: doc.id, title, url: canonicalUrl });
  }
  const now = new Date();
  await db(`source_endpoints?id=eq.${endpoint.id}`, {
    method: "PATCH", headers: { Prefer: "return=minimal" },
    body: JSON.stringify({
      etag: response.headers.get("etag"),
      last_modified_header: response.headers.get("last-modified"),
      last_checked_at: now.toISOString(),
      next_check_at: new Date(now.getTime() + endpoint.schedule_minutes * 60_000).toISOString(),
      retry_count: 0,
      last_error: null,
      last_error_at: null
    })
  });
  return { url: endpoint.endpoint_url, result: "feed_processed", feed_entries: entries.length, new_documents: results.length, documents: results };
}


async function fetchDirectoryPage(pageUrl, rootUrl, rootHtml) {
  const target = new URL(pageUrl);
  const root = new URL(rootUrl);
  if (target.hostname.toLowerCase() !== root.hostname.toLowerCase()) throw new Error("Directory crawl cannot leave the reviewed root hostname.");
  await assertPublicHost(target.hostname);
  if (!(await robotsAllows(target.href))) throw new Error("Robots policy disallows this path or could not be checked.");
  const response = await fetch(target, {
    headers: { "User-Agent": USER_AGENT },
    redirect: "error",
    signal: AbortSignal.timeout(15_000)
  });
  if (!response.ok) throw new Error("HTTP " + response.status);
  const contentType = (response.headers.get("content-type") || "").split(";")[0].toLowerCase();
  if (contentType !== "text/html" && contentType !== "application/xhtml+xml") {
    return { status: response.status, contentType, finalUrl: response.url || target.href, html: "" };
  }
  const bytes = await readBounded(response, Math.min(MAX_BYTES, 2 * 1024 * 1024));
  return {
    status: response.status,
    contentType,
    finalUrl: response.url || target.href,
    html: new TextDecoder("utf-8", { fatal: false }).decode(bytes)
  };
}

async function collect(endpoint) {
  const url = new URL(endpoint.endpoint_url);
  if (!["http:", "https:"].includes(url.protocol)) throw new Error("Only HTTP(S) endpoints are supported.");
  if (!ALLOWED_HOSTS.includes(url.hostname.toLowerCase())) throw new Error("Source hostname is not in VIYAN_ALLOWED_SOURCE_HOSTS.");
  await assertPublicHost(url.hostname);
  if (!(await robotsAllows(url.href))) throw new Error("Robots policy disallows this path or could not be checked.");
  const conditional = {};
  if (endpoint.etag) conditional["If-None-Match"] = endpoint.etag;
  if (endpoint.last_modified_header) conditional["If-Modified-Since"] = endpoint.last_modified_header;
  const response = await fetch(url, { headers: { "User-Agent": USER_AGENT, ...conditional }, redirect: "error", signal: AbortSignal.timeout(25_000) });
  if (response.status === 304) {
    await db(`source_endpoints?id=eq.${endpoint.id}`, { method: "PATCH", headers: { Prefer: "return=minimal" }, body: JSON.stringify({ last_checked_at: new Date().toISOString(), next_check_at: new Date(Date.now() + endpoint.schedule_minutes * 60_000).toISOString(), retry_count: 0, last_error: null, last_error_at: null }) });
    return { url: url.href, result: "unchanged" };
  }
  if (!response.ok) throw new Error(`HTTP ${response.status}`);
  const declared = Number(response.headers.get("content-length") || 0);
  if (declared > MAX_BYTES) throw new Error(`Response exceeds size limit (${declared} bytes).`);
  const buffer = await readBounded(response, MAX_BYTES);
  const mime = (response.headers.get("content-type") || "application/octet-stream").split(";")[0].toLowerCase();
  const pathLooksPdf = url.pathname.toLowerCase().endsWith(".pdf");
  const isPdf = mime === "application/pdf" || (pathLooksPdf && mime === "application/octet-stream");
  if (pathLooksPdf && !isPdf) throw new Error("PDF-looking URL returned a non-PDF content type.");
  const isHtml = mime === "text/html" || mime === "application/xhtml+xml";
  const isFeed = mime.includes("rss") || mime.includes("atom") || mime === "application/feed+json" || endpoint.collection_method === "rss";
  if (!isHtml && !isFeed && !isPdf && !mime.startsWith("text/") && !mime.includes("json")) throw new Error(`Unsupported content type: ${mime}`);
  const raw = new TextDecoder("utf-8", { fatal: false }).decode(buffer);
  if (isFeed) {
    const entries = parseFeedEntries(raw, mime);
    return collectFeedItems(endpoint, entries, buffer, mime, response);
  }
  let discoveredCandidates = [];
  if (isHtml && endpoint.collection_method === "html") {
    const rootUrl = response.url || url.href;
    const pageLimit = Number(process.env.VIYAN_DIRECTORY_MAX_PAGES || 40);
    const depthLimit = Number(process.env.VIYAN_DIRECTORY_MAX_DEPTH || 2);
    const discovery = await discoverDirectoryTree({
      roots: [rootUrl],
      allowedHosts: [url.hostname],
      maxPages: pageLimit,
      maxDepth: depthLimit,
      fetchPage: async pageUrl => {
        if (pageUrl === rootUrl) return {
          status: response.status,
          contentType: mime,
          finalUrl: rootUrl,
          html: raw
        };
        return fetchDirectoryPage(pageUrl, rootUrl, raw);
      }
    });
    discoveredCandidates = discovery.candidates;
  }
  if (isPdf && !(buffer[0] === 0x25 && buffer[1] === 0x50 && buffer[2] === 0x44 && buffer[3] === 0x46)) throw new Error("Response content is not a valid PDF signature.");
  const extracted = isHtml ? htmlText(raw) : isPdf ? "" : raw.replace(/<[^>]+>/g, " ").trim();
  const digest = sha(buffer);
  const title = isHtml ? (raw.match(/<title[^>]*>([\s\S]*?)<\/title>/i)?.[1] || null) : null;
  const canonicalUrl = response.url || url.href;
  const extension = isPdf ? "pdf" : isHtml ? "html" : "txt";
  const rawPath = `${endpoint.source_id}/${digest}.${extension}`;
  const document = await db("source_documents?on_conflict=source_id,canonical_url,content_hash", {
    method: "POST", headers: { Prefer: "resolution=ignore-duplicates,return=representation" },
    body: JSON.stringify({ source_id: endpoint.source_id, endpoint_id: endpoint.id, canonical_url: canonicalUrl, title: title ? htmlText(title).slice(0, 500) : null, content_hash: digest, mime_type: mime, extraction_status: isPdf ? "pending_pdf_extraction" : "text_extracted", metadata: { collector_version: "0.3.0", fetched_bytes: buffer.byteLength, text_excerpt: extracted.slice(0, MAX_TEXT), text_truncated: extracted.length > MAX_TEXT, requires_pdf_worker: isPdf, final_url: canonicalUrl, raw_storage_path: rawPath } })
  });
  let doc = document?.[0];
  if (!doc?.id) {
    const existing = await db(`source_documents?select=id&source_id=eq.${endpoint.source_id}&content_hash=eq.${digest}&canonical_url=eq.${encodeURIComponent(canonicalUrl)}&limit=1`);
    doc = existing?.[0];
  }
  if (!doc?.id) throw new Error("Source document was not returned after insert.");
  if (discoveredCandidates.length) {
    await db("source_link_candidates?on_conflict=source_id,canonical_url", {
      method: "POST",
      headers: { Prefer: "resolution=ignore-duplicates,return=minimal" },
      body: JSON.stringify(discoveredCandidates.map(link => ({
        source_id: endpoint.source_id,
        source_document_id: doc.id,
        discovered_url: link.discovered_url,
        canonical_url: link.canonical_url,
        link_text: link.link_text,
        discovery_method: link.discovery_method,
        discovered_from_url: link.discovered_from,
        discovery_depth: link.depth,
        review_status: "pending_review"
      })))
    });
  }
  await uploadPrivateObject(rawPath, buffer, mime);
  if (extracted) {
    const textPath = `${endpoint.source_id}/${digest}.txt`;
    await uploadPrivateObject(textPath, new TextEncoder().encode(extracted), "text/plain");
    await db(`source_documents?id=eq.${doc.id}`, { method: "PATCH", headers: { Prefer: "return=minimal" }, body: JSON.stringify({ extracted_text_location: textPath }) });
  }
  if (isPdf) await db("collection_jobs", { method: "POST", headers: { Prefer: "return=minimal" }, body: JSON.stringify({ source_document_id: doc.id, job_type: "extract_pdf_text", status: "queued", payload: { document_id: doc.id, source_id: endpoint.source_id, raw_storage_path: rawPath } }) });
  else await db("collection_jobs", { method: "POST", headers: { Prefer: "return=minimal" }, body: JSON.stringify({ source_document_id: doc.id, job_type: "classify_document", status: "queued", payload: { document_id: doc.id, source_id: endpoint.source_id } }) });
  await db(`source_endpoints?id=eq.${endpoint.id}`, { method: "PATCH", headers: { Prefer: "return=minimal" }, body: JSON.stringify({ etag: response.headers.get("etag"), last_modified_header: response.headers.get("last-modified"), last_checked_at: new Date().toISOString(), next_check_at: new Date(Date.now() + endpoint.schedule_minutes * 60_000).toISOString(), retry_count: 0, last_error: null, last_error_at: null }) });
  return { url: url.href, result: "captured", content_hash: digest, mime_type: mime, bytes: buffer.byteLength, document_id: doc?.id || null };
}

const now = encodeURIComponent(new Date().toISOString());
const endpoints = await db("source_endpoints?select=id,source_id,endpoint_url,collection_method,schedule_minutes,etag,last_modified_header,retry_count,official_sources!inner(is_active,terms_url,access_notes)&is_enabled=eq.true&or=(next_check_at.is.null,next_check_at.lte." + now + ")");
const queue = (endpoints || []).filter(endpoint => endpoint.official_sources?.is_active);
const results = [];
let cursor = 0;
async function worker() {
  while (cursor < queue.length) {
    const endpoint = queue[cursor++];
    try { results.push(await collect(endpoint)); }
    catch (error) {
      const message = error instanceof Error ? error.message : String(error);
      try { await recordFailure(endpoint, message); } catch {}
      results.push({ url: endpoint.endpoint_url, result: "failed", error: message });
    }
  }
}
await Promise.all(Array.from({ length: Math.min(3, queue.length) }, () => worker()));
process.stdout.write(JSON.stringify({ checked: results.length, results }, null, 2) + "\n");
