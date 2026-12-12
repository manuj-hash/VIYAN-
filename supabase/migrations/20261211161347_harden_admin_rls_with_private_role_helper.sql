create schema if not exists private;
revoke all on schema private from public, anon, authenticated;
grant usage on schema private to authenticated;

create or replace function private.has_admin_role(allowed_roles text[])
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.admin_users a
    where a.user_id = (select auth.uid())
      and a.role = any (allowed_roles)
  );
$$;

revoke all on function private.has_admin_role(text[]) from public, anon;
grant execute on function private.has_admin_role(text[]) to authenticated;

drop policy if exists "Super admins manage admin memberships" on public.admin_users;
create policy "Super admins manage admin memberships"
on public.admin_users for all to authenticated
using (private.has_admin_role(array['super_admin']))
with check (private.has_admin_role(array['super_admin']));

drop policy if exists "Reviewers manage opportunities" on public.opportunities;
create policy "Reviewers manage opportunities"
on public.opportunities for all to authenticated
using (private.has_admin_role(array['super_admin','reviewer']))
with check (private.has_admin_role(array['super_admin','reviewer']));

drop policy if exists "Reviewers manage benefits" on public.benefits;
create policy "Reviewers manage benefits"
on public.benefits for all to authenticated
using (private.has_admin_role(array['super_admin','reviewer']))
with check (private.has_admin_role(array['super_admin','reviewer']));

drop policy if exists "Reviewers manage application cycles" on public.application_cycles;
create policy "Reviewers manage application cycles"
on public.application_cycles for all to authenticated
using (private.has_admin_role(array['super_admin','reviewer']))
with check (private.has_admin_role(array['super_admin','reviewer']));

drop policy if exists "Reviewers manage required documents" on public.required_documents;
create policy "Reviewers manage required documents"
on public.required_documents for all to authenticated
using (private.has_admin_role(array['super_admin','reviewer']))
with check (private.has_admin_role(array['super_admin','reviewer']));

drop policy if exists "Reviewers manage eligibility rules" on public.eligibility_rules;
create policy "Reviewers manage eligibility rules"
on public.eligibility_rules for all to authenticated
using (private.has_admin_role(array['super_admin','reviewer']))
with check (private.has_admin_role(array['super_admin','reviewer']));

drop policy if exists "Reviewers manage opportunity evidence" on public.opportunity_evidence;
create policy "Reviewers manage opportunity evidence"
on public.opportunity_evidence for all to authenticated
using (private.has_admin_role(array['super_admin','reviewer']))
with check (private.has_admin_role(array['super_admin','reviewer']));

drop policy if exists "Reviewers manage verification records" on public.verification_records;
create policy "Reviewers manage verification records"
on public.verification_records for all to authenticated
using (private.has_admin_role(array['super_admin','reviewer']))
with check (private.has_admin_role(array['super_admin','reviewer']));

drop policy if exists "Reviewers manage opportunity changes" on public.opportunity_changes;
create policy "Reviewers manage opportunity changes"
on public.opportunity_changes for all to authenticated
using (private.has_admin_role(array['super_admin','reviewer']))
with check (private.has_admin_role(array['super_admin','reviewer']));

drop policy if exists "Source managers maintain official sources" on public.official_sources;
create policy "Source managers maintain official sources"
on public.official_sources for all to authenticated
using (private.has_admin_role(array['super_admin','source_manager']))
with check (private.has_admin_role(array['super_admin','source_manager']));

drop policy if exists "Source managers maintain source endpoints" on public.source_endpoints;
create policy "Source managers maintain source endpoints"
on public.source_endpoints for all to authenticated
using (private.has_admin_role(array['super_admin','source_manager']))
with check (private.has_admin_role(array['super_admin','source_manager']));

drop policy if exists "Source managers maintain source documents" on public.source_documents;
create policy "Source managers maintain source documents"
on public.source_documents for all to authenticated
using (private.has_admin_role(array['super_admin','source_manager','reviewer']))
with check (private.has_admin_role(array['super_admin','source_manager','reviewer']));

drop policy if exists "Source managers maintain collection jobs" on public.collection_jobs;
create policy "Source managers maintain collection jobs"
on public.collection_jobs for all to authenticated
using (private.has_admin_role(array['super_admin','source_manager']))
with check (private.has_admin_role(array['super_admin','source_manager']));

drop policy if exists "Source managers maintain collection failures" on public.collection_failures;
create policy "Source managers maintain collection failures"
on public.collection_failures for all to authenticated
using (private.has_admin_role(array['super_admin','source_manager']))
with check (private.has_admin_role(array['super_admin','source_manager']));

drop policy if exists "Source managers maintain source check runs" on public.source_check_runs;
create policy "Source managers maintain source check runs"
on public.source_check_runs for all to authenticated
using (private.has_admin_role(array['super_admin','source_manager']))
with check (private.has_admin_role(array['super_admin','source_manager']));

drop policy if exists "Source managers maintain worker heartbeats" on public.worker_heartbeats;
create policy "Source managers maintain worker heartbeats"
on public.worker_heartbeats for all to authenticated
using (private.has_admin_role(array['super_admin','source_manager']))
with check (private.has_admin_role(array['super_admin','source_manager']));

drop policy if exists "Admins read audit logs" on public.audit_logs;
create policy "Admins read audit logs"
on public.audit_logs for select to authenticated
using (private.has_admin_role(array['super_admin','reviewer','source_manager','support']));

drop policy if exists "Admins create audit logs" on public.audit_logs;
create policy "Admins create audit logs"
on public.audit_logs for insert to authenticated
with check (
 actor_user_id = (select auth.uid())
 and private.has_admin_role(array['super_admin','reviewer','source_manager','support'])
);

drop policy if exists "Admins manage categories" on public.categories;
create policy "Admins manage categories"
on public.categories for all to authenticated
using (private.has_admin_role(array['super_admin','reviewer']))
with check (private.has_admin_role(array['super_admin','reviewer']));
