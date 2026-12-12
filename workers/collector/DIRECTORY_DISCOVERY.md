# Multi-level official directory discovery

A bounded breadth-first discovery utility for reviewed public directory roots.

- Defaults: maximum 40 pages, depth 2, 100 links per page.
- Hard limits: 250 pages and depth 4.
- Only hosts in an explicit allowlist are followed.
- Redirects outside the allowlist are rejected.
- Login/account/admin/search paths are excluded by default.
- Every discovered link is a review candidate, not an active source endpoint.
- The caller must enforce robots.txt, DNS/IP safety, authorization, timeouts and response byte limits in `fetchPage`.
- No source is activated and no data is published.

This module is intentionally a tested traversal primitive. It is not yet wired to the production collector or database queue. That integration requires the source catalog and link-candidate migrations to be merged and approved.
