import test from "node:test";
import assert from "node:assert/strict";
import { classifyCollectorFailure, formatHealthError } from "./source-health.mjs";

test("classifies missing endpoints without implying an opportunity ended", () => {
  assert.deepEqual(classifyCollectorFailure(new Error("HTTP 404")), {
    status: "unavailable", category: "endpoint_not_found", message: "HTTP 404"
  });
});

test("classifies gone endpoints as unavailable, not discontinued schemes", () => {
  assert.equal(classifyCollectorFailure("HTTP 410").status, "unavailable");
});

test("distinguishes permission restrictions and rate limiting", () => {
  assert.equal(classifyCollectorFailure("HTTP 403").category, "access_restricted");
  assert.equal(classifyCollectorFailure("HTTP 429").category, "rate_limited");
});

test("classifies server and network failures as degraded", () => {
  assert.equal(classifyCollectorFailure("HTTP 503").category, "remote_server_error");
  assert.equal(classifyCollectorFailure("getaddrinfo ENOTFOUND example.gov.in").category, "network_or_dns_error");
  assert.equal(classifyCollectorFailure("The operation timed out").category, "timeout");
});

test("policy and safety blocks are not mislabeled as broken links", () => {
  assert.equal(classifyCollectorFailure("Robots policy disallows this path").status, "blocked");
  assert.equal(classifyCollectorFailure("Source hostname is not in VIYAN_ALLOWED_SOURCE_HOSTS.").category, "policy_or_safety_block");
});

test("formats bounded diagnostic state for the existing endpoint error field", () => {
  const result = formatHealthError("HTTP 404");
  assert.equal(result.storedMessage, "[health:unavailable][category:endpoint_not_found] HTTP 404");
});
