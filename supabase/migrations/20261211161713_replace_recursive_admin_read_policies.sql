drop policy if exists "Admins read collection failures" on public.collection_failures;
create policy "Admins read collection failures"
on public.collection_failures for select to authenticated
using (private.has_admin_role(array['super_admin','source_manager']));

drop policy if exists "Admins read collection jobs" on public.collection_jobs;
create policy "Admins read collection jobs"
on public.collection_jobs for select to authenticated
using (private.has_admin_role(array['super_admin','source_manager','reviewer']));

drop policy if exists "Admins read official sources" on public.official_sources;
create policy "Admins read official sources"
on public.official_sources for select to authenticated
using (private.has_admin_role(array['super_admin','source_manager','reviewer']));

drop policy if exists "Admins read source check runs" on public.source_check_runs;
create policy "Admins read source check runs"
on public.source_check_runs for select to authenticated
using (private.has_admin_role(array['super_admin','source_manager','reviewer']));

drop policy if exists "Admins read source documents" on public.source_documents;
create policy "Admins read source documents"
on public.source_documents for select to authenticated
using (private.has_admin_role(array['super_admin','source_manager','reviewer']));

drop policy if exists "Admins read source endpoints" on public.source_endpoints;
create policy "Admins read source endpoints"
on public.source_endpoints for select to authenticated
using (private.has_admin_role(array['super_admin','source_manager','reviewer']));

drop policy if exists "Admins read worker heartbeats" on public.worker_heartbeats;
create policy "Admins read worker heartbeats"
on public.worker_heartbeats for select to authenticated
using (private.has_admin_role(array['super_admin','source_manager']));

drop policy if exists "Support staff read submissions" on public.user_submissions;
create policy "Support staff read submissions"
on public.user_submissions for select to authenticated
using (private.has_admin_role(array['super_admin','reviewer','support']));

drop policy if exists "Support staff update submissions" on public.user_submissions;
create policy "Support staff update submissions"
on public.user_submissions for update to authenticated
using (private.has_admin_role(array['super_admin','support']))
with check (private.has_admin_role(array['super_admin','support']));
