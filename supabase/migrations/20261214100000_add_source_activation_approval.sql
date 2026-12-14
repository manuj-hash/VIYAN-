-- Two-person activation approval for provisioned official sources.
-- The worker's VIYAN_ALLOWED_SOURCE_HOSTS remains a separate deployment setting.
create table if not exists public.source_activation_reviews (
  id uuid primary key default gen_random_uuid(),
  endpoint_id uuid not null unique references public.source_endpoints(id) on delete restrict,
  onboarding_review_id uuid not null references public.source_onboarding_reviews(id) on delete restrict,
  allowlist_host text not null,
  allowlist_config_ref text not null,
  collector_allowlist_confirmed boolean not null default false,
  permission_reconfirmed_at timestamptz,
  robots_rechecked_at timestamptz,
  terms_rechecked_at timestamptz,
  technical_smoke_test_notes text not null,
  activation_status text not null default 'draft'
    check (activation_status in ('draft','pending_approval','activated','rejected')),
  requested_by uuid references auth.users(id),
  requested_at timestamptz,
  approved_by uuid references auth.users(id),
  approved_at timestamptz,
  rejection_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists source_activation_status_idx
  on public.source_activation_reviews(activation_status, created_at desc);

alter table public.source_activation_reviews enable row level security;
revoke all on public.source_activation_reviews from public, anon, authenticated;
grant select, insert, update on public.source_activation_reviews to authenticated;
grant all on public.source_activation_reviews to service_role;

create policy "Source admins inspect activation reviews"
on public.source_activation_reviews for select to authenticated
using (private.has_admin_role(array['super_admin','source_manager','reviewer']));

create policy "Source managers create activation reviews"
on public.source_activation_reviews for insert to authenticated
with check (
  requested_by = (select auth.uid())
  and private.has_admin_role(array['super_admin','source_manager'])
);

create policy "Source managers update draft activation reviews"
on public.source_activation_reviews for update to authenticated
using (
  private.has_admin_role(array['super_admin','source_manager'])
  and activation_status = 'draft'
)
with check (
  private.has_admin_role(array['super_admin','source_manager'])
  and activation_status in ('draft','pending_approval')
);

create or replace function public.request_source_activation(
  p_endpoint_id uuid,
  p_allowlist_host text,
  p_allowlist_config_ref text,
  p_collector_allowlist_confirmed boolean,
  p_permission_reconfirmed_at timestamptz,
  p_robots_rechecked_at timestamptz,
  p_terms_rechecked_at timestamptz,
  p_technical_smoke_test_notes text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $activation$
declare
  v_endpoint public.source_endpoints%rowtype;
  v_source public.official_sources%rowtype;
  v_onboarding public.source_onboarding_reviews%rowtype;
  v_candidate public.source_link_candidates%rowtype;
  v_host text;
  v_review_id uuid;
begin
  if not private.has_admin_role(array['super_admin','source_manager']) then
    raise exception 'Source manager permission required';
  end if;

  select * into v_endpoint
  from public.source_endpoints
  where id = p_endpoint_id
  for update;
  if not found then raise exception 'Source endpoint not found'; end if;

  select * into v_source
  from public.official_sources
  where id = v_endpoint.source_id
  for share;
  if not found then raise exception 'Official source not found'; end if;

  if v_source.is_active or v_endpoint.is_enabled then
    raise exception 'Source or endpoint is already active';
  end if;

  select * into v_onboarding
  from public.source_onboarding_reviews
  where source_endpoint_id = v_endpoint.id
    and official_source_id = v_source.id
    and onboarding_status = 'provisioned'
  for share;
  if not found then raise exception 'A provisioned onboarding review is required'; end if;

  select * into v_candidate
  from public.source_link_candidates
  where id = v_onboarding.source_link_candidate_id
  for share;
  if not found or v_candidate.review_status <> 'approved' then
    raise exception 'The discovered source link is no longer approved';
  end if;

  v_host := lower(split_part(regexp_replace(v_endpoint.endpoint_url, '^https?://', '', 'i'), '/', 1));
  v_host := split_part(v_host, ':', 1);
  if p_allowlist_host is null or lower(trim(p_allowlist_host)) <> v_host then
    raise exception 'Allowlist host must exactly match the endpoint hostname';
  end if;
  if not p_collector_allowlist_confirmed
     or length(trim(coalesce(p_allowlist_config_ref,''))) < 5
     or p_permission_reconfirmed_at is null
     or p_permission_reconfirmed_at < now() - interval '7 days'
     or p_permission_reconfirmed_at > now() + interval '5 minutes'
     or p_robots_rechecked_at is null
     or p_robots_rechecked_at < now() - interval '7 days'
     or p_robots_rechecked_at > now() + interval '5 minutes'
     or p_terms_rechecked_at is null
     or p_terms_rechecked_at < now() - interval '30 days'
     or p_terms_rechecked_at > now() + interval '5 minutes'
     or length(trim(coalesce(p_technical_smoke_test_notes,''))) < 20 then
    raise exception 'Allowlist, permission, robots, terms and technical evidence must be current and complete';
  end if;

  insert into public.source_activation_reviews (
    endpoint_id, onboarding_review_id, allowlist_host, allowlist_config_ref,
    collector_allowlist_confirmed, permission_reconfirmed_at, robots_rechecked_at,
    terms_rechecked_at, technical_smoke_test_notes, activation_status,
    requested_by, requested_at
  ) values (
    v_endpoint.id, v_onboarding.id, v_host, trim(p_allowlist_config_ref),
    true, p_permission_reconfirmed_at, p_robots_rechecked_at,
    p_terms_rechecked_at, trim(p_technical_smoke_test_notes),
    'pending_approval', (select auth.uid()), now()
  )
  on conflict (endpoint_id) do update
  set onboarding_review_id = excluded.onboarding_review_id,
      allowlist_host = excluded.allowlist_host,
      allowlist_config_ref = excluded.allowlist_config_ref,
      collector_allowlist_confirmed = excluded.collector_allowlist_confirmed,
      permission_reconfirmed_at = excluded.permission_reconfirmed_at,
      robots_rechecked_at = excluded.robots_rechecked_at,
      terms_rechecked_at = excluded.terms_rechecked_at,
      technical_smoke_test_notes = excluded.technical_smoke_test_notes,
      activation_status = 'pending_approval',
      requested_by = (select auth.uid()),
      requested_at = now(),
      approved_by = null,
      approved_at = null,
      rejection_reason = null,
      updated_at = now()
  where public.source_activation_reviews.activation_status in ('draft','rejected');

  select id into v_review_id
  from public.source_activation_reviews
  where endpoint_id = v_endpoint.id;

  if v_review_id is null then
    raise exception 'An activation request is already awaiting approval or has already been activated';
  end if;

  insert into public.audit_logs(actor_user_id, action, entity_type, entity_id, details)
  values (
    (select auth.uid()), 'source_activation_requested', 'source_activation_review',
    v_review_id,
    jsonb_build_object('endpoint_id', v_endpoint.id, 'source_id', v_source.id,
      'allowlist_host', v_host, 'activation_status', 'pending_approval')
  );

  return v_review_id;
end;
$activation$;

create or replace function public.approve_source_activation(p_review_id uuid)
returns table(source_id uuid, endpoint_id uuid)
language plpgsql
security definer
set search_path = ''
as $activation$
declare
  v_review public.source_activation_reviews%rowtype;
  v_endpoint public.source_endpoints%rowtype;
  v_source public.official_sources%rowtype;
  v_onboarding public.source_onboarding_reviews%rowtype;
  v_candidate public.source_link_candidates%rowtype;
  v_host text;
begin
  if not private.has_admin_role(array['super_admin']) then
    raise exception 'Super admin approval required for source activation';
  end if;

  select * into v_review
  from public.source_activation_reviews
  where id = p_review_id
  for update;
  if not found or v_review.activation_status <> 'pending_approval' then
    raise exception 'Pending activation review not found';
  end if;
  if v_review.requested_by = (select auth.uid()) then
    raise exception 'A different super admin must approve this activation request';
  end if;

  select * into v_endpoint
  from public.source_endpoints
  where id = v_review.endpoint_id
  for update;
  if not found or v_endpoint.is_enabled then
    raise exception 'Endpoint is missing or already enabled';
  end if;

  select * into v_source
  from public.official_sources
  where id = v_endpoint.source_id
  for update;
  if not found or v_source.is_active then
    raise exception 'Source is missing or already active';
  end if;

  select * into v_onboarding
  from public.source_onboarding_reviews
  where id = v_review.onboarding_review_id
    and source_endpoint_id = v_endpoint.id
    and official_source_id = v_source.id
    and onboarding_status = 'provisioned'
  for share;
  if not found then raise exception 'Provisioned onboarding evidence is missing'; end if;

  select * into v_candidate
  from public.source_link_candidates
  where id = v_onboarding.source_link_candidate_id
  for share;
  if not found or v_candidate.review_status <> 'approved' then
    raise exception 'Source link approval has been withdrawn';
  end if;

  v_host := lower(split_part(regexp_replace(v_endpoint.endpoint_url, '^https?://', '', 'i'), '/', 1));
  v_host := split_part(v_host, ':', 1);
  if v_host <> v_review.allowlist_host
     or not v_review.collector_allowlist_confirmed
     or length(trim(v_review.allowlist_config_ref)) < 5
     or v_review.permission_reconfirmed_at is null
     or v_review.permission_reconfirmed_at < now() - interval '7 days'
     or v_review.permission_reconfirmed_at > now() + interval '5 minutes'
     or v_review.robots_rechecked_at is null
     or v_review.robots_rechecked_at < now() - interval '7 days'
     or v_review.robots_rechecked_at > now() + interval '5 minutes'
     or v_review.terms_rechecked_at is null
     or v_review.terms_rechecked_at < now() - interval '30 days'
     or v_review.terms_rechecked_at > now() + interval '5 minutes'
     or length(trim(v_review.technical_smoke_test_notes)) < 20 then
    raise exception 'Activation evidence is stale or incomplete';
  end if;

  update public.official_sources
  set is_active = true, robots_checked_at = v_review.robots_rechecked_at,
      updated_at = now()
  where id = v_source.id;

  update public.source_endpoints
  set is_enabled = true, next_check_at = now()
  where id = v_endpoint.id;

  update public.source_activation_reviews
  set activation_status = 'activated',
      approved_by = (select auth.uid()),
      approved_at = now(),
      updated_at = now()
  where id = p_review_id;

  insert into public.audit_logs(actor_user_id, action, entity_type, entity_id, details)
  values (
    (select auth.uid()), 'source_activated', 'source_activation_review',
    p_review_id,
    jsonb_build_object('source_id', v_source.id, 'endpoint_id', v_endpoint.id,
      'host', v_host, 'source_active', true, 'endpoint_enabled', true,
      'requested_by', v_review.requested_by, 'approved_by', (select auth.uid()))
  );

  return query select v_source.id, v_endpoint.id;
end;
$activation$;

revoke all on function public.request_source_activation(uuid,text,text,boolean,timestamptz,timestamptz,timestamptz,text) from public, anon, authenticated;
grant execute on function public.request_source_activation(uuid,text,text,boolean,timestamptz,timestamptz,timestamptz,text) to authenticated;

revoke all on function public.approve_source_activation(uuid) from public, anon, authenticated;
grant execute on function public.approve_source_activation(uuid) to authenticated;

comment on function public.approve_source_activation(uuid) is
  'Super-admin, two-person activation. Enables a source and endpoint only after fresh policy evidence and collector allowlist attestation. Does not modify deployment environment variables.';
