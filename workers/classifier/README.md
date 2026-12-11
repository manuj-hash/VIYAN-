# Viyan deterministic candidate classifier

Processes queued `classify_document` jobs. It scans extracted document text for scheme, service, benefit, scholarship, pension, fee-waiver, camp and announcement language (including selected Tamil terms), and creates **unverified review candidates** linked to the source document.

It does not create public opportunities, establish eligibility, determine whether a scheme is currently active, or assert that a phrase is a scheme. Keyword matching can produce false positives and miss valid opportunities. Every candidate must be checked against the original official document and current circulars by a reviewer.

## Environment

- `VIYAN_SUPABASE_URL`
- `VIYAN_SUPABASE_SERVICE_ROLE_KEY` (server-side secret only)
- Optional `VIYAN_CLASSIFIER_BATCH_SIZE` (default 10)

Run with Node.js 22.12+: `node classifier.mjs`.
