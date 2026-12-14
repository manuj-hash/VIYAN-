# Viyan source collector

This is a conservative source monitor. It parses supported RSS, Atom and JSON Feed entries into individual source documents, queues classification, and never publishes opportunities or decides eligibility.

## Safety defaults

- Runs only source endpoints with `is_enabled = true` whose parent source is active.
- Refuses to run unless `VIYAN_COLLECTION_ACKNOWLEDGED=true` is explicitly set after the operator has checked the source's terms, permissions and access notes.
- Checks robots.txt and fails closed when it cannot read the policy.
- Uses conditional requests (ETag / Last-Modified), request timeouts and a 5 MB default response cap.
- Stores a SHA-256 content fingerprint and bounded text excerpt in source document metadata.
- Parses RSS, Atom and JSON Feed entries individually; stores feed evidence privately and queues each entry for classification.
- Checks up to three approved endpoints concurrently.
- Applies exponential retry backoff to failed endpoints (15 minutes increasing to a 24-hour maximum) and clears retry state after a successful check.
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

The collector handles public HTML/text and RSS/Atom/JSON Feed endpoints. Feed entries are stored as separate source documents. PDF discovery is recorded for a later extraction worker. Feed parser tests can be run with `node --test feed-adapter.test.mjs`. It does not bypass logins, CAPTCHAs, paywalls, API subscriptions, rate limits or robots restrictions. API Setu subscriptions and credentials must be obtained through its official approval process before an API endpoint is configured.

## Current source state

The initial source registry is intentionally inactive and all endpoints are disabled. Verify each source URL, access terms, robots policy, permitted use, endpoint format and schedule before enabling it. A successful HTTP fetch is not proof that the content is authoritative or that its claims are current.

## Scheduled GitHub Actions run

The repository workflow `.github/workflows/official-source-collector.yml` supports manual runs and a six-hour schedule after it is merged into the default branch. It is deliberately fail-closed until the repository is configured.

Before enabling it, add these GitHub Actions repository secrets:
- `VIYAN_SUPABASE_URL`
- `VIYAN_SUPABASE_SERVICE_ROLE_KEY`

Add these repository variables only after reviewing the exact sources and their permitted access:
- `VIYAN_ALLOWED_SOURCE_HOSTS`: comma-separated hostnames approved for collection.
- `VIYAN_COLLECTION_ACKNOWLEDGED`: set to `true` only after source-by-source terms, authorization and robots review.

Do not set the acknowledgement or host allowlist for unreviewed sources. The workflow does not activate sources or endpoints in Supabase; the collector still processes only records already marked active/enabled. Keep the service-role key in GitHub Secrets, never in repository files.
