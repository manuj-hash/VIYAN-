# Supabase

This directory will hold the Viyan database configuration and version-controlled SQL migrations.

The Supabase project is created in the Mumbai region. The database is currently empty; no application tables or migrations have been applied yet.


The follow-up migration `20261212090000_archive_preview_demo_opportunities.sql` archives rows tagged `metadata.demo_record=true`, so illustrative preview records are not exposed in public discovery on a fresh database setup.

## Migration principles

- Design the schema around stable opportunity records and separate application cycles.
- Preserve official source evidence, verification decisions and change history.
- Enable Row Level Security on every table in an exposed schema.
- Write policies based on each table's actual access model; do not rely on RLS being enabled without policies.
- Keep privileged keys and database passwords out of source control.
- Review and test migrations before applying them to the connected project.

No production or sample opportunity records should be represented as verified live data.
