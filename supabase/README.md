# Supabase

This directory contains the version-controlled SQL migration history for the Viyan Supabase project.

The connected project is hosted in the Mumbai region. At the time this migration history was restored, the live database already contained 25 public tables and 12 recorded migrations. This pull request restores those historical migration files into Git; it does not apply them to the connected database.

The follow-up migration `20261212090000_archive_preview_demo_opportunities.sql` archives rows tagged `metadata.demo_record=true`, so illustrative preview records are not exposed in public discovery on a fresh database setup.

## Migration principles

- Treat the connected database's migration history as the baseline; do not blindly reapply restored historical migrations.
- Preserve official source evidence, verification decisions and change history.
- Enable Row Level Security on every table in an exposed schema.
- Write policies based on each table's actual access model; do not rely on RLS being enabled without policies.
- Keep privileged keys and database passwords out of source control.
- Review and test migrations against a disposable local database before applying new migrations to the connected project.
- Never activate source endpoints or publish opportunity records as part of a schema migration.

At the time of the baseline inspection, all configured official sources and endpoints were disabled, and no collected source documents, candidates, collection jobs or published opportunities existed. The five illustrative opportunity records were archived in the connected project.
