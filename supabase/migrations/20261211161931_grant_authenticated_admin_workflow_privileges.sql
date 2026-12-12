-- SQL privileges are required in addition to RLS policies.
grant select on public.admin_users to authenticated;
grant select, insert on public.audit_logs to authenticated;

grant select, insert, update on public.opportunities to authenticated;
grant select, insert, update on public.benefits to authenticated;
grant select, insert, update on public.application_cycles to authenticated;
grant select, insert, update on public.required_documents to authenticated;
grant select, insert, update on public.eligibility_rules to authenticated;
grant select, insert, update on public.opportunity_evidence to authenticated;
grant select, insert, update on public.opportunity_changes to authenticated;
grant select, insert on public.verification_records to authenticated;
grant select, insert, update on public.categories to authenticated;

grant select on public.official_sources to authenticated;
grant update on public.official_sources to authenticated;
grant select, update on public.source_endpoints to authenticated;
grant select on public.source_documents to authenticated;
grant select, update on public.collection_jobs to authenticated;
grant select on public.collection_failures to authenticated;
grant select on public.source_check_runs to authenticated;
grant select on public.worker_heartbeats to authenticated;

grant update on public.user_submissions to authenticated;

-- Keep candidate access explicit; RLS still limits rows to reviewers and source managers.
grant select, update on public.opportunity_candidates to authenticated;
revoke all on public.opportunity_candidates from anon;
