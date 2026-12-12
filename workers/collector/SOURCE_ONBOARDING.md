# Approved source onboarding

This migration introduces a controlled path from an approved discovered URL to an inactive source registry record.

## Required review evidence
- Candidate must already be marked approved in the source-link review queue.
- Authority, source type, government level and applicability must be recorded.
- Permission basis and evidence must be recorded. Public reachability alone is not permission.
- Public access must be confirmed.
- robots.txt must have been checked recently and must allow the intended path.
- Technical review must pass before the record can be marked ready for provisioning.

## Provisioning behavior
The `provision_approved_source(review_id)` function is restricted to source managers and super admins. It creates:
- one `official_sources` row with `is_active = false`;
- one `source_endpoints` row with `is_enabled = false`;
- an audit log entry recording the inactive state.

It does not enable collection, schedule a worker, or publish opportunity data. Activation remains a separate, deliberate operation after the source is added to the collector host allowlist and all policy checks are complete.

## Operational warning
Robots and permission checks are time-sensitive and source-specific. This workflow records reviewer attestations; it does not automatically establish legal authorization or independently guarantee compliance. Restricted sites, login-only content and sources whose terms prohibit automated access must not be onboarded.
