import test from "node:test";
import assert from "node:assert/strict";
import { extractOpportunityFields } from "./structured-extractor.mjs";

test("extracts eligibility, benefit, rupee amount, deadline and official URL as evidence", () => {
  const text = [
    "Government of Tamil Nadu Department of Welfare",
    "Students from eligible low-income families may apply.",
    "Scholarship benefit of ₹12,000 per year will be provided.",
    "Last date to apply is 30/06/2027.",
    "Apply at https://department.tn.gov.in/scholarship"
  ].join("\n");
  const result = extractOpportunityFields(text);
  assert.equal(result.requires_human_verification, true);
  assert.match(result.eligibility_evidence[0].evidence_excerpt, /eligible low-income/);
  assert.match(result.benefit_evidence[0].evidence_excerpt, /Scholarship benefit/);
  assert.equal(result.monetary_benefit_evidence[0].numeric_part, "12,000");
  assert.equal(result.application_date_evidence[0].raw, "30/06/2027");
  assert.deepEqual(result.official_urls_found, ["https://department.tn.gov.in/scholarship"]);
});

test("does not invent missing dates, amounts or eligibility", () => {
  const result = extractOpportunityFields("Government service available for residents.");
  assert.equal(result.application_date_evidence.length, 0);
  assert.equal(result.monetary_benefit_evidence.length, 0);
  assert.equal(result.eligibility_evidence.length, 0);
});

test("recognizes Tamil eligibility and benefit clues", () => {
  const result = extractOpportunityFields("மாணவர்கள் தகுதி பெற்றவர்கள். உதவித்தொகை ₹5,000 வழங்கப்படும்.");
  assert.equal(result.eligibility_evidence.length, 1);
  assert.equal(result.benefit_evidence.length, 1);
  assert.equal(result.monetary_benefit_evidence.length, 1);
});
