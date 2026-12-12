// Deterministic field extraction from official source text.
// Extracted values are evidence leads, not verified facts or eligibility decisions.
const datePatterns = [
  /\b(\d{1,2}[/-]\d{1,2}[/-]\d{4})\b/g,
  /\b(\d{1,2}\s+(?:Jan(?:uary)?|Feb(?:ruary)?|Mar(?:ch)?|Apr(?:il)?|May|Jun(?:e)?|Jul(?:y)?|Aug(?:ust)?|Sep(?:tember)?|Oct(?:ober)?|Nov(?:ember)?|Dec(?:ember)?)\s+\d{4})\b/gi
];
const dateLine = /\b(last date|deadline|apply by|applications? (?:open|close)|from .* to |valid (?:from|until)|commences?|ends?)\b|கடைசி தேதி|விண்ணப்பம் தொடங்க|விண்ணப்பிக்க இறுதி நாள்/i;
const eligibilityLine = /\b(eligib(?:le|ility)|applicant must|only .* applicants|residents? of|annual income|family income|age limit|minimum age|maximum age|students? studying|belongs to)\b|தகுதி|வயது வரம்பு|குடும்ப வருமானம்|மாணவர்கள்/i;
const benefitLine = /\b(benefit|assistance|grant|subsidy|scholarship|pension|reimbursement|financial support|incentive|free of cost|fee waiver)\b|உதவித்தொகை|மானியம்|ஓய்வூதியம்|கட்டண விலக்கு|நிதியுதவி/i;
const authorityLine = /\b(ministry|department|directorate|commissionerate|government of|municipal corporation|district collector|board|authority)\b|அமைச்சகம்|துறை|இயக்குநரகம்|வாரியம்/i;
const rupeePattern = /(?:₹|\bINR\b|\bRs\.?\s*)\s?([\d,]+(?:\.\d{1,2})?)(?:\s*(lakh|lac|crore|cr|thousand|ஆயிரம்|லட்சம்|கோடி))?/gi;
const urls = text => [...new Set((text.match(/https?:\/\/[^\s<>"')\]]+/gi) || []).map(x => x.replace(/[.,;]+$/, "")))].slice(0, 20);
const linesOf = text => String(text || "").split(/\r?\n/).map(x => x.replace(/\s+/g, " ").trim()).filter(x => x.length >= 8 && x.length <= 700);
const unique = values => [...new Set(values)];
function findLines(lines, pattern, max = 8) {
  return unique(lines.filter(line => pattern.test(line))).slice(0, max).map(evidence_excerpt => ({ evidence_excerpt }));
}
function findDates(lines) {
  const out = [];
  for (const line of lines) {
    if (!dateLine.test(line)) continue;
    for (const pattern of datePatterns) {
      pattern.lastIndex = 0;
      for (const match of line.matchAll(pattern)) out.push({ raw: match[1], evidence_excerpt: line });
    }
  }
  return out.slice(0, 20);
}
function findAmounts(lines) {
  const out = [];
  for (const line of lines) {
    if (!benefitLine.test(line)) continue;
    rupeePattern.lastIndex = 0;
    for (const match of line.matchAll(rupeePattern)) {
      out.push({ raw_amount: match[0].trim(), numeric_part: match[1], unit: match[2] || null, evidence_excerpt: line });
    }
  }
  return out.slice(0, 20);
}
export function extractOpportunityFields(text) {
  const source = String(text || "");
  const lines = linesOf(source);
  const dateEvidence = findDates(lines);
  return {
    extraction_method: "deterministic_regex_evidence_hints_v1",
    requires_human_verification: true,
    eligibility_evidence: findLines(lines, eligibilityLine),
    benefit_evidence: findLines(lines, benefitLine),
    issuing_authority_evidence: findLines(lines, authorityLine, 5),
    application_date_evidence: dateEvidence,
    monetary_benefit_evidence: findAmounts(lines),
    official_urls_found: urls(source),
    limitations: [
      "Dates are retained as source text; no locale-dependent date interpretation is attempted.",
      "Amounts are retained as source text; units and payment frequency require verification.",
      "Eligibility wording is evidence only; no applicant eligibility is calculated.",
      "A missing field means not extracted, not that the opportunity has no such condition."
    ]
  };
}
