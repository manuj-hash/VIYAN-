-- Controlled onboarding for source-link candidates.
-- Provisioning creates inactive registry records only. Activation remains a separate action.
create table if not exists public.source_onboarding_reviews (
  id uuid primary key default gen_random_uuid(),
  source_link_candidate_id uuid not null unique
    references public.source_link_candidates(id) on delete restrict,
  proposed_name text not null,
  authority_name text not null,
  source_type text not null
    check (source_type in ('api','website','rss','email_feed','pdf_repository','other')),
  government_level text not null
    check (government_level in ('central','state','district','local','other')),
  state_code text,
  district_code text,
  terms_url text,
  permission_basis text not null,
  permission_evidence_url text,
  robots_checked_at timestamptz,
  robots_allows_collection boolean not null default false,
  public_access_confirmed boolean not null default false,
  collection_method text not null
    check (collection_method in ('api','rss','html','pdf_index','sitemap','manual')),
  schedule_minutes integer not null default 360 check (schedule_minutes >= 15),
  rate_limit_per_minute integer not null default 5 check (rate_limit_per_minute between 1 and 60),
  technical_review_status text not null default 'pending'
    check (technical_review_status in ('pending','passed','blocked')),
  technical_review_notes text,
  onboarding_status text not null default 'draft'
    check (onboarding_status in ('draft','ready_for_provisioning','provisioned','rejected')),
  official_source_id uuid references public.official_sources(id),
  source_endpoint_id uuid references public.source_endpoints(id),
  created_by uuid not null references auth.users(id),
  reviewed_by uuid references auth.users(id),
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (
    onboarding_status <> 'ready_for_provisioning'
    or (
      length(trim(proposed_name)) >= 3
      and length(trim(authority_name)) >= 3
      and length(trim(permission_basis)) >= 20
      and public_access_confirmed
      and robots_allows_collection
      and robots_checked_at is not null
      and technical_review_status = 'passed'
    )
  )
);

create index if not exists source_onboarding_status_idx
  on public.source_onboarding_reviews(onboarding_status, created_at desc);

alter table public.source_onboarding_reviews enable row level security;
revoke all on public.source_onboarding_reviews from anon, authenticated;
grant select, insert on public.source_onboarding_reviews to authenticated;
grant update (
  proposed_name, authority_name, source_type, government_level, state_code, district_code,
  terms_url, permission_basis, permission_evidence_url, robots_checked_at,
  robots_allows_collection, public_access_confirmed, collection_method,
  schedule_minutes, rate_limit_per_minute, technical_review_status,
  technical_review_notes, updated_at
) on public.source_onboarding_reviews to authenticated;
grant all on public.source_onboarding_reviews to service_role;

create policy "Source managers inspect onboarding reviews"
on public.source_onboarding_reviews for select to authenticated
using (private.has_admin_role(array['super_admin','source_manager','reviewer']));

create policy "Source managers create onboarding reviews"
on public.source_onboarding_reviews for insert to authenticated
with check (
  created_by = (select auth.uid())
  and private.has_admin_role(array['super_admin','source_manager'])
);

create policy "Source managers update onboarding reviews"
on public.source_onboarding_reviews for update to authenticated
using (private.has_admin_role(array['super_admin','source_manager']))
with check (private.has_admin_role(array['super_admin','source_manager']));

create or replace function public.mark_source_ready_for_provisioning(p_review_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $onboarding$
declare
  v_review public.source_onboarding_reviews%rowtype;
begin
  if not private.has_admin_role(array['super_admin','source_manager']) then
    raise exception 'Source manager permission required';
  end if;

  select * into v_review
  from public.source_onboarding_reviews
  where id = p_review_id
  for update;

  if not found then raise exception 'Onboarding review not found'; end if;
  if v_review.onboarding_status <> 'draft' then
    raise exception 'Only draft onboarding reviews can be submitted for provisioning';
  end if;
  if v_review.official_source_id is not null or v_review.source_endpoint_id is not null then
    raise exception 'This review is already provisioned';
  end if;
  if length(trim(v_review.proposed_name)) < 3
     or length(trim(v_review.authority_name)) < 3
     or length(trim(v_review.permission_basis)) < 20
     or not v_review.public_access_confirmed
     or not v_review.robots_allows_collection
     or v_review.robots_checked_at is null
     or v_review.robots_checked_at < now() - interval '7 days'
     or v_review.robots_checked_at > now() + interval '5 minutes'
     or v_review.technical_review_status <> 'passed'
     or length(trim(coalesce(v_review.technical_review_notes,''))) < 15 then
    raise exception 'Required permission, public access, recent robots and technical review evidence is incomplete';
  end if;

  update public.source_onboarding_reviews
  set onboarding_status = 'ready_for_provisioning',
      reviewed_by = (select auth.uid()),
      reviewed_at = now(),
      updated_at = now()
  where id = p_review_id;
end;
$onboarding$;

revoke all on function public.mark_source_ready_for_provisioning(uuid) from public, anon, authenticated;
grant execute on function public.mark_source_ready_for_provisioning(uuid) to authenticated;

create or replace function public.provision_approved_source(p_review_id uuid)
returns table(source_id uuid, endpoint_id uuid)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_review public.source_onboarding_reviews%rowtype;
  v_candidate public.source_link_candidates%rowtype;
  v_source_id uuid;
  v_endpoint_id uuid;
begin
  if not private.has_admin_role(array['super_admin','source_manager']) then
    raise exception 'Source manager permission required';
  end if;

  select * into v_review
  from public.source_onboarding_reviews
  where id = p_review_id
  for update;

  if not found then raise exception 'Onboarding review not found'; end if;
  if v_review.onboarding_status <> 'ready_for_provisioning' then
    raise exception 'Onboarding review is not ready for provisioning';
  end if;
  if v_review.robots_checked_at is null
     or v_review.robots_checked_at < now() - interval '7 days'
     or v_review.robots_checked_at > now() + interval '5 minutes'
     or not v_review.robots_allows_collection
     or not v_review.public_access_confirmed
     or v_review.technical_review_status <> 'passed' then
    raise exception 'Source permission or technical checks are stale or incomplete';
  end if;

  select * into v_candidate
  from public.source_link_candidates
  where id = v_review.source_link_candidate_id
  for share;

  if not found or v_candidate.review_status <> 'approved' then
    raise exception 'Source link must be approved before provisioning';
  end if;

  if v_review.official_source_id is not null or v_review.source_endpoint_id is not null then
    raise exception 'Source has already been provisioned';
  end if;

  insert into public.official_sources (
    name, authority_name, base_url, source_type, government_level,
    state_code, district_code, terms_url, access_notes, is_active
  ) values (
    v_review.proposed_name, v_review.authority_name, v_candidate.canonical_url,
    v_review.source_type, v_review.government_level, v_review.state_code,
    v_review.district_code, v_review.terms_url,
    'Permission basis: ' || v_review.permission_basis ||
    coalesce(' | Evidence: ' || v_review.permission_evidence_url, '') ||
    ' | Robots checked: ' || v_review.robots_checked_at::text,
    false
  ) returning id into v_source_id;

  insert into public.source_endpoints (
    source_id, endpoint_url, collection_method, schedule_minutes,
    rate_limit_per_minute, is_enabled
  ) values (
    v_source_id, v_candidate.canonical_url, v_review.collection_method,
    v_review.schedule_minutes, v_review.rate_limit_per_minute, false
  ) returning id into v_endpoint_id;

  update public.source_onboarding_reviews
  set onboarding_status = 'provisioned',
      official_source_id = v_source_id,
      source_endpoint_id = v_endpoint_id,
      reviewed_by = (select auth.uid()),
      reviewed_at = now(),
      updated_at = now()
  where id = p_review_id;

  insert into public.audit_logs(actor_user_id, action, entity_type, entity_id, details)
  values (
    (select auth.uid()), 'source_provisioned_inactive', 'source_onboarding_review',
    p_review_id,
    jsonb_build_object('source_id', v_source_id, 'endpoint_id', v_endpoint_id,
      'source_active', false, 'endpoint_enabled', false)
  );

  return query select v_source_id, v_endpoint_id;
end;
$$;

revoke all on function public.provision_approved_source(uuid) from public, anon, authenticated;
grant execute on function public.provision_approved_source(uuid) to authenticated;
comment on function public.provision_approved_source(uuid) is
  'Creates official source and endpoint records disabled. Does not activate collection.';
