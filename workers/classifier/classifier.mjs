import { findBestIdentityMatch } from "./identity-matcher.mjs";

const SUPABASE_URL = process.env.VIYAN_SUPABASE_URL;
const SERVICE_KEY = process.env.VIYAN_SUPABASE_SERVICE_ROLE_KEY;
const BATCH_SIZE = Number(process.env.VIYAN_CLASSIFIER_BATCH_SIZE || 10);
const MAX_CANDIDATES_PER_DOCUMENT = 20;
if (!SUPABASE_URL || !SERVICE_KEY) throw new Error("Set VIYAN_SUPABASE_URL and VIYAN_SUPABASE_SERVICE_ROLE_KEY.");
const base = SUPABASE_URL.replace(/\/$/, "");
const headers = { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, "Content-Type": "application/json" };

async function db(path, init = {}) {
  const response = await fetch(`${base}/rest/v1/${path}`, { ...init, headers: { ...headers, ...(init.headers || {}) } });
  const body = response.status === 204 ? null : await response.text();
  if (!response.ok) throw new Error(`Supabase ${response.status}: ${body?.slice(0, 800)}`);
  return body ? JSON.parse(body) : null;
}
const norm = value => String(value || "").replace(/\s+/g, " ").trim();
const candidatePatterns = [
  { type: "scheme", re: /\b(scheme|yojana|programme|program|welfare|scholarship|pension|subsidy|grant|financial assistance|benefit)\b|திட்டம்|நலத்திட்டம்|உதவித்தொகை|மானியம்|ஓய்வூதியம்/i },
  { type: "service", re: /\b(service|certificate|registration|application service|citizen service|online service)\b|சேவை|சான்றிதழ்/i },
  { type: "fee_waiver", re: /\b(fee waiver|fee exemption|concession|free of cost|no fee)\b|கட்டண விலக்கு|கட்டணமில்லா/i },
  { type: "camp", re: /\b(camp|special drive|outreach camp|medical camp)\b|முகாம்/i },
  { type: "announcement", re: /\b(government order|notification|press release|deadline extended|last date extended|guidelines)\b|அரசாணை|அறிவிப்பு/i }
];
function classify(line) {
  return candidatePatterns.find(pattern => pattern.re.test(line))?.type || null;
}
function extractCandidates(doc) {
  const metadata = doc.metadata || {};
  const text = String(metadata.text_excerpt || "");
  if (!text.trim()) return [];
  const lines = text.split(/\r?\n/).map(norm).filter(line => line.length >= 12 && line.length <= 240);
  const candidates = [];
  const seen = new Set();
  for (let i = 0; i < lines.length && candidates.length < MAX_CANDIDATES_PER_DOCUMENT; i++) {
    const line = lines[i];
    const type = classify(line);
    if (!type || line.split(" ").length < 2) continue;
    const title = line.replace(/^[\d.\-•*\s]+/, "").replace(/[|:–—]+$/, "").trim();
    const key = title.toLocaleLowerCase();
    if (key.length < 8 || seen.has(key)) continue;
    seen.add(key);
    const summary = lines.slice(i + 1, i + 4).filter(x => !classify(x)).join(" ").slice(0, 900) || null;
    const corroboration = lines.slice(Math.max(0, i - 2), Math.min(lines.length, i + 5)).filter(x => classify(x)).length;
    const confidence = Math.min(0.82, 0.42 + (corroboration * 0.08) + (summary ? 0.06 : 0));
    candidates.push({
      source_document_id: doc.id,
      candidate_type: type,
      title: title.slice(0, 240),
      summary,
      candidate_payload: {
        source_url: doc.canonical_url,
        source_document_title: doc.title,
        detection_excerpt: line.slice(0, 500),
        detection_method: "deterministic_heading_keyword_scan",
        publication_status: "not_verified",
        note: "A heuristic candidate only. A reviewer must inspect the official document and confirm the scheme/service details."
      },
      detection_method: "deterministic_heading_keyword_scan",
      confidence,
      review_status: "pending_review"
    });
  }
  return candidates;
}
async function main() {
  const now = encodeURIComponent(new Date().toISOString());
  const jobs = await db("collection_jobs?select=id,source_document_id,attempts,payload&status=eq.queued&job_type=eq.classify_document&available_at=lte." + now + "&order=created_at.asc&limit=" + BATCH_SIZE);
  const results = [];
  for (const job of jobs || []) {
    const claimed = await db(`collection_jobs?id=eq.${job.id}&status=eq.queued`, {
      method: "PATCH", headers: { Prefer: "return=representation" },
      body: JSON.stringify({ status: "processing", locked_at: new Date().toISOString(), attempts: job.attempts + 1 })
    });
    if (!claimed?.length) continue;
    try {
      if (!job.source_document_id) throw new Error("Classification job has no source_document_id.");
      const docs = await db(`source_documents?select=id,title,canonical_url,metadata,extraction_status&id=eq.${job.source_document_id}&limit=1`);
      const doc = docs?.[0];
      if (!doc) throw new Error("Source document not found.");
      if (!doc.metadata?.text_excerpt) throw new Error("No extracted text excerpt is available; PDF extraction or OCR is still required.");
      const candidates = extractCandidates(doc);
      if (candidates.length) {
        // Advisory matching only. No automatic merges, rejections or publication.
        const [existingOpportunities, existingCandidates] = await Promise.all([
          db("opportunities?select=id,title&publication_status=neq.archived&limit=5000"),
          db("opportunity_candidates?select=id,title,source_document_id,review_status&review_status=neq.rejected&order=created_at.desc&limit=5000")
        ]);
        const checkedAt = new Date().toISOString();
        for (const candidate of candidates) {
          const match = findBestIdentityMatch(candidate, existingOpportunities || [], existingCandidates || []);
          candidate.identity_match_checked_at = checkedAt;
          if (!match) continue;
          candidate.identity_match_type = match.type;
          candidate.identity_match_score = Number(match.score.toFixed(3));
          candidate.identity_match_reason = match.reason;
          if (match.type === "existing_opportunity") candidate.matched_opportunity_id = match.id;
          if (match.type === "existing_candidate") candidate.possible_duplicate_candidate_id = match.id;
          candidate.candidate_payload.identity_match = {
            type: match.type, matched_id: match.id,
            score: Number(match.score.toFixed(3)), reason: match.reason,
            requires_human_review: true
          };
        }
        await db("opportunity_candidates?on_conflict=source_document_id,title", {
        method: "POST",
        headers: { Prefer: "resolution=ignore-duplicates,return=minimal" },
          body: JSON.stringify(candidates)
        });
      }
      const nextMetadata = { ...doc.metadata, candidate_detection: { method: "deterministic_heading_keyword_scan", candidates_found: candidates.length, checked_at: new Date().toISOString(), human_review_required: true } };
      await db(`source_documents?id=eq.${doc.id}`, { method: "PATCH", headers: { Prefer: "return=minimal" }, body: JSON.stringify({ metadata: nextMetadata }) });
      await db(`collection_jobs?id=eq.${job.id}`, { method: "PATCH", headers: { Prefer: "return=minimal" }, body: JSON.stringify({ status: "completed", completed_at: new Date().toISOString(), last_error: null, payload: { ...(job.payload || {}), candidate_count: candidates.length } }) });
      results.push({ job_id: job.id, status: "completed", candidates: candidates.length });
    } catch (error) {
      const message = error instanceof Error ? error.message : String(error);
      try {
        await db("collection_failures", { method: "POST", headers: { Prefer: "return=minimal" }, body: JSON.stringify({ job_id: job.id, failure_type: "document_classification", message: message.slice(0, 1000) }) });
        await db(`collection_jobs?id=eq.${job.id}`, { method: "PATCH", headers: { Prefer: "return=minimal" }, body: JSON.stringify({ status: "failed", completed_at: new Date().toISOString(), last_error: message.slice(0, 1000) }) });
      } catch {}
      results.push({ job_id: job.id, status: "failed", error: message });
    }
  }
  process.stdout.write(JSON.stringify({ claimed: results.length, results }, null, 2) + "\n");
}
await main();
