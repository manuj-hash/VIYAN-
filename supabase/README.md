# Supabase

Viyan's Supabase project is hosted in the Mumbai region (PostgreSQL 17).

## Database state

The connected database currently has 25 public tables and 12 applied migrations. The SQL files in `migrations/` were restored from the database's recorded migration history so the repository can track the existing schema.

The restored files describe the current baseline; they are not a command to reapply them to the already-migrated project. Before changing schema, compare local migration state with the linked project's migration history.


The follow-up migration `20261212090000_archive_preview_demo_opportunities.sql` archives rows tagged `metadata.demo_record=true`, so illustrative preview records are not exposed in public discovery on a fresh database setup.

## Migration principles

- Design the schema around stable opportunity records and separate application cycles.
- Preserve official source evidence, verification decisions and change history.
- Enable Row Level Security on every table in an exposed schema.
- Write policies based on each table's actual access model; do not rely on RLS being enabled without policies.
- Keep privileged keys and database passwords out of source control.
- Review and test migrations before applying them to the connected project.
- Never treat sample or unverified opportunity records as verified live data.

## Current collection setup

The source registry is seeded, but all 14 official sources and all 14 endpoints are currently disabled. Do not enable them in bulk. Review each source's official access terms, robots policy, endpoint behavior and parser support before activation.

The collector requires explicit operator acknowledgement and an explicit host allowlist. Keep service-role credentials only in the worker's secret environment, never in the browser or repository.
