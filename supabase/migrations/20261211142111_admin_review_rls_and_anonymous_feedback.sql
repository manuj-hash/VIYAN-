-- Viyan admin access and public feedback corrections.
-- Admin membership is provisioned manually by a trusted project owner; no browser can self-promote.
create policy "Admins can read their own membership"
on public.admin_users for select to authenticated
using (user_id = (select auth.uid()));

create policy "Super admins manage admin memberships"
on public.admin_users for all to authenticated
using (exists (
  select 1 from public.admin_users me
  where me.user_id = (select auth.uid()) and me.role = 'super_admin'
))
with check (exists (
  select 1 from public.admin_users me
  where me.user_id = (select auth.uid()) and me.role = 'super_admin'
));

-- Source registry: all admins can inspect; source managers and super admins can maintain.
create policy "Admins read official sources"
on public.official_sources for select to authenticated
using (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid())));
create policy "Source managers maintain official sources"
on public.official_sources for all to authenticated
using (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid()) and me.role in ('super_admin','source_manager')))
with check (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid()) and me.role in ('super_admin','source_manager')));

create policy "Admins read source endpoints"
on public.source_endpoints for select to authenticated
using (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid())));
create policy "Source managers maintain source endpoints"
on public.source_endpoints for all to authenticated
using (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid()) and me.role in ('super_admin','source_manager')))
with check (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid()) and me.role in ('super_admin','source_manager')));

-- Internal collection and monitoring data is never public.
create policy "Admins read source documents"
on public.source_documents for select to authenticated
using (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid())));
create policy "Source managers maintain source documents"
on public.source_documents for all to authenticated
using (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid()) and me.role in ('super_admin','source_manager')))
with check (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid()) and me.role in ('super_admin','source_manager')));

create policy "Admins read collection jobs"
on public.collection_jobs for select to authenticated
using (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid())));
create policy "Source managers maintain collection jobs"
on public.collection_jobs for all to authenticated
using (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid()) and me.role in ('super_admin','source_manager')))
with check (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid()) and me.role in ('super_admin','source_manager')));

create policy "Admins read collection failures"
on public.collection_failures for select to authenticated
using (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid())));
create policy "Source managers maintain collection failures"
on public.collection_failures for all to authenticated
using (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid()) and me.role in ('super_admin','source_manager')))
with check (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid()) and me.role in ('super_admin','source_manager')));

create policy "Admins read source check runs"
on public.source_check_runs for select to authenticated
using (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid())));
create policy "Source managers maintain source check runs"
on public.source_check_runs for all to authenticated
using (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid()) and me.role in ('super_admin','source_manager')))
with check (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid()) and me.role in ('super_admin','source_manager')));

create policy "Admins read worker heartbeats"
on public.worker_heartbeats for select to authenticated
using (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid())));
create policy "Source managers maintain worker heartbeats"
on public.worker_heartbeats for all to authenticated
using (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid()) and me.role in ('super_admin','source_manager')))
with check (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid()) and me.role in ('super_admin','source_manager')));

-- Review and publication authority belongs to reviewers and super admins.
create policy "Reviewers manage opportunities"
on public.opportunities for all to authenticated
using (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid()) and me.role in ('super_admin','reviewer')))
with check (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid()) and me.role in ('super_admin','reviewer')));
create policy "Reviewers manage benefits"
on public.benefits for all to authenticated
using (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid()) and me.role in ('super_admin','reviewer')))
with check (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid()) and me.role in ('super_admin','reviewer')));
create policy "Reviewers manage eligibility rules"
on public.eligibility_rules for all to authenticated
using (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid()) and me.role in ('super_admin','reviewer')))
with check (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid()) and me.role in ('super_admin','reviewer')));
create policy "Reviewers manage application cycles"
on public.application_cycles for all to authenticated
using (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid()) and me.role in ('super_admin','reviewer')))
with check (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid()) and me.role in ('super_admin','reviewer')));
create policy "Reviewers manage required documents"
on public.required_documents for all to authenticated
using (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid()) and me.role in ('super_admin','reviewer')))
with check (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid()) and me.role in ('super_admin','reviewer')));
create policy "Reviewers manage opportunity evidence"
on public.opportunity_evidence for all to authenticated
using (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid()) and me.role in ('super_admin','reviewer')))
with check (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid()) and me.role in ('super_admin','reviewer')));
create policy "Reviewers manage opportunity changes"
on public.opportunity_changes for all to authenticated
using (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid()) and me.role in ('super_admin','reviewer')))
with check (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid()) and me.role in ('super_admin','reviewer')));
create policy "Reviewers manage verification records"
on public.verification_records for all to authenticated
using (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid()) and me.role in ('super_admin','reviewer')))
with check (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid()) and me.role in ('super_admin','reviewer')));
create policy "Admins manage categories"
on public.categories for all to authenticated
using (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid())))
with check (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid())));

-- Support staff can read and update incoming corrections; reviewers/super admins can too.
create policy "Support staff read submissions"
on public.user_submissions for select to authenticated
using (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid()) and me.role in ('super_admin','reviewer','support')));
create policy "Support staff update submissions"
on public.user_submissions for update to authenticated
using (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid()) and me.role in ('super_admin','reviewer','support')))
with check (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid()) and me.role in ('super_admin','reviewer','support')));

create policy "Admins read audit logs"
on public.audit_logs for select to authenticated
using (exists (select 1 from public.admin_users me where me.user_id=(select auth.uid())));

-- Anonymous users may submit a correction without creating an account; user_id must remain NULL.
grant insert on public.user_submissions to anon;
create policy "Anonymous visitors submit feedback"
on public.user_submissions for insert to anon
with check (user_id is null);
