# Viyan source collector

This is a conservative first-stage source monitor. It does not publish schemes, decide eligibility, or call an AI model.

## Safety defaults

- Runs only source endpoints with `is_enabled = true` whose parent source is active.
- Refuses to run unless `VIYAN_COLLECTION_ACKNOWLEDGED=true` is explicitly set after the operator has checked the source's terms, permissions and access notes.
- Checks robots.txt and fails closed when it cannot read the policy.
- Uses conditional requests (ETag / Last-Modified), request timeouts and a 5 MB default response cap.
- Stores a SHA-256 content fingerprint and bounded text excerpt in source document metadata.
- Queues extraction/classification jobs. It never turns collected content directly into a published opportunity.
- PDF content is marked for a separate PDF extraction worker; this collector does not pretend to extract PDF text.

## Configure

Use a dedicated server/worker environment, not the browser app:

- `VIYAN_SUPABASE_URL`
- `VIYAN_SUPABASE_SERVICE_ROLE_KEY` (secret; never commit or paste into chat)
- `VIYAN_COLLECTION_ACKNOWLEDGED=true` only after source-by-source authorization review
- Optional: `VIYAN_COLLECTOR_USER_AGENT`, `VIYAN_MAX_DOWNLOAD_BYTES`

## Run

From this directory with Node.js 22.12+:

```bash
node collector.mjs
```

The collector currently handles public HTML/text/RSS-like endpoints and records PDF discovery for a later extraction worker. It does not bypass logins, CAPTCHAs, paywalls, API subscriptions, rate limits or robots restrictions. API Setu subscriptions and credentials must be obtained through its official approval process before an API endpoint is configured.

## Current source state

The initial source registry is intentionally inactive and all endpoints are disabled. Verify each source URL, access terms, robots policy, permitted use, endpoint format and schedule before enabling it. A successful HTTP fetch is not proof that the content is authoritative or that its claims are current.
