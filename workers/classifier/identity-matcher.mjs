const STOP_WORDS = new Set([
  "a", "an", "and", "for", "of", "the", "to", "in", "on", "under", "with",
  "scheme", "yojana", "programme", "program", "initiative", "government",
  "india", "official", "department", "ministry", "தமிழ்நாடு", "அரசு", "திட்டம்"
]);

export function normalizeOpportunityTitle(value) {
  return String(value || "")
    .normalize("NFKC")
    .toLocaleLowerCase("en")
    .replace(/[^\p{L}\p{N}]+/gu, " ")
    .trim()
    .split(/\s+/u)
    .filter(token => token && !STOP_WORDS.has(token))
    .join(" ");
}

function tokenScore(left, right) {
  const a = new Set(normalizeOpportunityTitle(left).split(" ").filter(Boolean));
  const b = new Set(normalizeOpportunityTitle(right).split(" ").filter(Boolean));
  if (!a.size || !b.size) return 0;
  let intersection = 0;
  for (const token of a) if (b.has(token)) intersection++;
  // A single shared generic word must not create a duplicate warning.
  if (intersection < 2 && !(a.size === 1 && b.size === 1 && intersection === 1)) return 0;
  const jaccard = intersection / (a.size + b.size - intersection);
  const containment = intersection / Math.min(a.size, b.size);
  return Math.max(jaccard, containment * 0.88);
}

function yearTokens(value) {
  return new Set((String(value || "").match(/\b(?:19|20)\d{2}\b/g) || []));
}

function compareTitles(candidateTitle, existingTitle) {
  const score = tokenScore(candidateTitle, existingTitle);
  const candidateYears = yearTokens(candidateTitle);
  const existingYears = yearTokens(existingTitle);
  const hasDifferentYears = candidateYears.size && existingYears.size &&
    ![...candidateYears].some(year => existingYears.has(year));
  return { score, hasDifferentYears };
}

/**
 * Returns an advisory identity match. The caller must keep the candidate in
 * review: a match may be a new annual application cycle or an update, not a
 * duplicate announcement.
 */
export function findBestIdentityMatch(candidate, opportunities = [], candidates = [], threshold = 0.72) {
  const matches = [];

  for (const opportunity of opportunities) {
    if (!opportunity?.id || !opportunity?.title) continue;
    const comparison = compareTitles(candidate.title, opportunity.title);
    if (comparison.score >= threshold) {
      matches.push({
        type: "existing_opportunity",
        id: opportunity.id,
        score: comparison.score,
        reason: comparison.hasDifferentYears
          ? "Similar opportunity title; year differs. Check whether this is a new application cycle or a revised scheme."
          : "Similar normalized title to an existing opportunity. Confirm identity and whether this is an update."
      });
    }
  }

  for (const prior of candidates) {
    if (!prior?.id || !prior?.title || prior.source_document_id === candidate.source_document_id) continue;
    const comparison = compareTitles(candidate.title, prior.title);
    if (comparison.score >= threshold) {
      matches.push({
        type: "existing_candidate",
        id: prior.id,
        score: comparison.score,
        reason: comparison.hasDifferentYears
          ? "Similar candidate title from another document; year differs. This may represent a new annual cycle."
          : "Similar candidate title from another document. Review both official sources before treating them as duplicates."
      });
    }
  }

  matches.sort((a, b) => b.score - a.score);
  return matches[0] || null;
}
