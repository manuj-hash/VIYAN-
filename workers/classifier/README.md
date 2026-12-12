# Viyan deterministic candidate classifier

Processes queued `classify_document` jobs. It scans extracted document text for scheme, service, benefit, scholarship, pension, fee-waiver, camp and announcement language (including selected Tamil terms), and creates **unverified review candidates** linked to the source document.

It does not create public opportunities, establish eligibility, determine whether a scheme is currently active, or assert that a phrase is a scheme. Keyword matching can produce false positives and miss valid opportunities. Every candidate must be checked against the original official document and current circulars by a reviewer.

## Environment

- `VIYAN_SUPABASE_URL`
- `VIYAN_SUPABASE_SERVICE_ROLE_KEY` (server-side secret only)
- Optional `VIYAN_CLASSIFIER_BATCH_SIZE` (default 10)

Run with Node.js 22.12+: `node classifier.mjs`.

## Opportunity identity matching

The classifier now compares each detected candidate with active/published opportunity identities and recent non-rejected candidates using Unicode-aware title normalization and token similarity. Likely matches are stored as advisory links with a score and explanation.

- A match to an existing opportunity is stored in `matched_opportunity_id`.
- A match to another document's candidate is stored in `possible_duplicate_candidate_id`.
- Different years are explicitly flagged as a possible new annual cycle.
- Matching never auto-merges, deletes, rejects or publishes a candidate.
- Reviewers must inspect the source evidence and decide whether the record is a duplicate, a new cycle, or an update.

The current worker checks a bounded set of up to 5,000 active opportunities and 5,000 recent candidates per classifier batch. This is a first-pass implementation; large-scale nationwide matching will need indexed retrieval and pagination before production-scale ingestion.
