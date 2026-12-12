# Opportunity lifecycle engine

This package contains deterministic lifecycle rules and a Supabase SQL refresh function.

## Rules
- Permanent + officially ongoing opportunities stay open without an application cycle or closing date.
- Temporary pause, official end, and official discontinuation take precedence.
- Recurring opportunities retain one identity; each application cycle is a separate row.
- Cycle dates move announced/upcoming/open cycles to upcoming, open, or deadline_passed.
- A recurring opportunity with no known current cycle is upcoming; a past cycle is retained and is not duplicated.
- Unknown availability is left unchanged. Missing dates never prove permanence or discontinuation.
- Draft and in-review records are not changed by the SQL function.
- No record is deleted, auto-published, or automatically archived.

## Database execution
Migration `20261212141000_add_opportunity_lifecycle_refresh.sql` creates
`public.refresh_opportunity_lifecycle(p_as_of)`. It is executable only by
`service_role`. It returns counts of updated cycles and opportunities.

The function is not scheduled by this migration. Add a scheduler only after
reviewing and approving the migration and the runtime environment. Do not run
against live Supabase before the migration is reviewed and approved.

## Tests
Run with Node.js:
```bash
node --test workers/lifecycle/lifecycle.test.mjs
```
