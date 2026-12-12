# Integrated official directory discovery

For HTML endpoints configured with collection method `html`, the collector now:
1. Fetches and validates the reviewed root endpoint.
2. Uses the bounded breadth-first directory discovery module.
3. Applies the existing hostname allowlist, DNS/IP safety check, robots.txt check, request timeout and bounded response size to each child page.
4. Stores discovered same-host links in `source_link_candidates` with source document, discovery page and depth provenance.
5. Leaves every discovered link in `pending_review`; it never creates or enables source endpoints automatically.

Environment controls:
- `VIYAN_DIRECTORY_MAX_PAGES` defaults to 40 (hard maximum 250).
- `VIYAN_DIRECTORY_MAX_DEPTH` defaults to 2 (hard maximum 4).

This requires the source-link queue migration and the directory provenance migration to be applied before execution. It is not enabled against live Supabase and no source collection was run.
