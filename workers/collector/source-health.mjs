const RULES = [
  { pattern: /robots policy disallows|robots\.txt|not in VIYAN_ALLOWED_SOURCE_HOSTS|private, loopback or reserved/i, status: "blocked", category: "policy_or_safety_block" },
  { pattern: /HTTP 401|HTTP 403/i, status: "restricted", category: "access_restricted" },
  { pattern: /HTTP 404|HTTP 410/i, status: "unavailable", category: "endpoint_not_found" },
  { pattern: /HTTP 429/i, status: "degraded", category: "rate_limited" },
  { pattern: /HTTP 5\d\d/i, status: "degraded", category: "remote_server_error" },
  { pattern: /timeout|timed out|AbortError|UND_ERR_CONNECT_TIMEOUT/i, status: "degraded", category: "timeout" },
  { pattern: /ENOTFOUND|EAI_AGAIN|ECONNREFUSED|ECONNRESET|DNS/i, status: "degraded", category: "network_or_dns_error" },
  { pattern: /Unsupported content type|non-PDF content type|not a valid PDF signature/i, status: "degraded", category: "unexpected_content" },
  { pattern: /exceeds configured size limit|exceeds size limit/i, status: "degraded", category: "response_too_large" }
];

export function classifyCollectorFailure(error) {
  const message = error instanceof Error ? error.message : String(error ?? "Unknown collector failure");
  const rule = RULES.find(item => item.pattern.test(message));
  return {
    status: rule?.status || "degraded",
    category: rule?.category || "unknown_failure",
    message: message.slice(0, 1000)
  };
}

export function formatHealthError(error) {
  const health = classifyCollectorFailure(error);
  return { ...health, storedMessage: `[health:${health.status}][category:${health.category}] ${health.message}`.slice(0, 1000) };
}
