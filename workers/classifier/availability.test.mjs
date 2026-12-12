import test from "node:test";
import assert from "node:assert/strict";
import { classifyAvailability } from "./availability.mjs";

test("explicit continuous availability is classified as permanent", () => {
  const result = classifyAvailability("This service is available throughout the year. Apply any time.");
  assert.equal(result.availability_model, "permanent");
  assert.equal(result.availability_status, "ongoing");
  assert.equal(result.application_mode, "continuous");
  assert.equal(result.review_required, true);
});

test("annual scheme is recurring, not permanent", () => {
  const result = classifyAvailability("Applications open every year for eligible students.");
  assert.equal(result.availability_model, "recurring");
  assert.equal(result.application_mode, "periodic");
});

test("closing date means limited period, not permanently ended", () => {
  const result = classifyAvailability("Applications close on 30 June.", { applicationClosesAt: "2027-06-30" });
  assert.equal(result.availability_model, "limited_period");
  assert.equal(result.availability_status, "unknown");
});

test("missing deadline alone never implies permanent availability", () => {
  const result = classifyAvailability("Financial assistance for eligible families.");
  assert.equal(result.availability_model, "unknown");
  assert.equal(result.availability_status, "unknown");
});

test("Tamil continuity wording is recognized conservatively", () => {
  const result = classifyAvailability("இந்த சேவை ஆண்டு முழுவதும் வழங்கப்படும்.");
  assert.equal(result.availability_model, "permanent");
});
