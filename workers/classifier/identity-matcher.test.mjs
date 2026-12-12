import test from "node:test";
import assert from "node:assert/strict";
import { findBestIdentityMatch, normalizeOpportunityTitle } from "./identity-matcher.mjs";

test("normalizes punctuation, case and generic scheme words", () => {
  assert.equal(
    normalizeOpportunityTitle("PM-KISAN Samman Nidhi Yojana"),
    normalizeOpportunityTitle("PM KISAN Samman Nidhi Scheme")
  );
});

test("matches a candidate to an existing opportunity without merging it", () => {
  const match = findBestIdentityMatch(
    { title: "PM Kisan Samman Nidhi Yojana", source_document_id: "doc-new" },
    [{ id: "opp-1", title: "PM-KISAN Samman Nidhi Scheme" }]
  );
  assert.equal(match.type, "existing_opportunity");
  assert.equal(match.id, "opp-1");
  assert.ok(match.score >= 0.72);
});

test("recognizes possible new annual cycle and explains the year difference", () => {
  const match = findBestIdentityMatch(
    { title: "National Scholarship Programme 2026", source_document_id: "doc-2026" },
    [],
    [{ id: "candidate-2025", title: "National Scholarship Programme 2025", source_document_id: "doc-2025" }]
  );
  assert.equal(match.type, "existing_candidate");
  assert.match(match.reason, /new annual cycle/i);
});

test("does not compare candidates from the same source document", () => {
  const match = findBestIdentityMatch(
    { title: "Tamil Nadu Student Scholarship", source_document_id: "doc-1" },
    [],
    [{ id: "candidate-1", title: "Tamil Nadu Student Scholarship Scheme", source_document_id: "doc-1" }]
  );
  assert.equal(match, null);
});

test("does not match unrelated opportunities", () => {
  const match = findBestIdentityMatch(
    { title: "Farmer Irrigation Equipment Subsidy", source_document_id: "doc-new" },
    [{ id: "opp-1", title: "Girl Child Education Scholarship" }]
  );
  assert.equal(match, null);
});

test("does not auto-mark or discard candidates", () => {
  const match = findBestIdentityMatch(
    { title: "PM Kisan Samman Nidhi", source_document_id: "doc-new" },
    [{ id: "opp-1", title: "PM Kisan Samman Nidhi" }]
  );
  assert.ok(match);
  assert.equal(match.type, "existing_opportunity");
  assert.equal(match.score, 1);
});

test("does not flag a single shared generic token as a duplicate", () => {
  const match = findBestIdentityMatch(
    { title: "Student Scholarship", source_document_id: "doc-new" },
    [{ id: "opp-1", title: "Student Employment" }]
  );
  assert.equal(match, null);
});
