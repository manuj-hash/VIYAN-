import { extractSameOriginLinks } from "./link-discovery.mjs";

const DEFAULT_EXCLUDED_PATH = /\/(?:login|logout|signin|signup|register|account|dashboard|admin|search|cart|checkout)(?:\/|$)/i;

export async function discoverDirectoryTree({
  roots,
  fetchPage,
  maxPages = 40,
  maxDepth = 2,
  maxLinksPerPage = 100,
  allowedHosts,
  excludePath = DEFAULT_EXCLUDED_PATH
}) {
  if (!Array.isArray(roots) || roots.length === 0) throw new Error("At least one reviewed root URL is required.");
  if (typeof fetchPage !== "function") throw new Error("fetchPage callback is required.");
  if (!Number.isInteger(maxPages) || maxPages < 1 || maxPages > 250) throw new Error("maxPages must be between 1 and 250.");
  if (!Number.isInteger(maxDepth) || maxDepth < 0 || maxDepth > 4) throw new Error("maxDepth must be between 0 and 4.");

  const hosts = new Set((allowedHosts || roots.map(root => new URL(root).hostname)).map(host => String(host).toLowerCase()));
  const queue = [];
  const seen = new Set();
  const candidates = new Map();
  const pages = [];
  const failures = [];
  let deferredCount = 0;

  for (const root of roots) {
    const url = new URL(root);
    if (!["http:", "https:"].includes(url.protocol) || !hosts.has(url.hostname.toLowerCase())) continue;
    url.hash = "";
    if (!seen.has(url.href)) {
      seen.add(url.href);
      queue.push({ url: url.href, depth: 0 });
    }
  }

  while (queue.length && pages.length < maxPages) {
    const current = queue.shift();
    let result;
    try {
      result = await fetchPage(current.url);
    } catch (error) {
      failures.push({ url: current.url, error: String(error?.message || error).slice(0, 300) });
      continue;
    }
    if (!result || result.status !== 200 || !/^(text\/html|application\/xhtml\+xml)(?:;|$)/i.test(result.contentType || "")) {
      failures.push({ url: current.url, error: "Not a successful HTML response." });
      continue;
    }
    const finalUrl = new URL(result.finalUrl || current.url);
    if (!hosts.has(finalUrl.hostname.toLowerCase()) || !["http:", "https:"].includes(finalUrl.protocol)) {
      failures.push({ url: current.url, error: "Redirected outside the reviewed host allowlist." });
      continue;
    }
    finalUrl.hash = "";
    pages.push({ url: finalUrl.href, depth: current.depth });
    const links = extractSameOriginLinks(result.html || "", finalUrl.href, { maxLinks: maxLinksPerPage });
    for (const link of links) {
      const target = new URL(link.canonical_url);
      if (!hosts.has(target.hostname.toLowerCase())) continue;
      if (excludePath.test(target.pathname)) continue;
      if (!candidates.has(link.canonical_url)) {
        candidates.set(link.canonical_url, {
          discovered_url: link.discovered_url,
          canonical_url: link.canonical_url,
          link_text: link.link_text,
          discovery_method: "bounded_multi_level_directory_crawl",
          discovered_from: finalUrl.href,
          depth: current.depth + 1
        });
      }
      if (current.depth < maxDepth && !seen.has(link.canonical_url)) {
        if (pages.length + queue.length < maxPages) {
          seen.add(link.canonical_url);
          queue.push({ url: link.canonical_url, depth: current.depth + 1 });
        } else {
          deferredCount += 1;
        }
      }
    }
  }

  return {
    pages_scanned: pages.length,
    candidates: [...candidates.values()],
    failures,
    truncated: queue.length > 0 || deferredCount > 0,
    remaining_queue: queue.length + deferredCount
  };
}
