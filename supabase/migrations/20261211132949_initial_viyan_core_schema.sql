create extension if not exists pgcrypto;

create type public.opportunity_publication_status as enum ('draft','in_review','published','archived');
create type public.opportunity_reliability as enum ('verified','not_confirmed','under_review','temporarily_unavailable','outdated');
create type public.opportunity_lifecycle_status as enum ('upcoming','open','deadline_passed','paused','closed','discontinued','form_not_released');
create type public.application_cycle_status as enum ('announced','upcoming','open','deadline_passed','closed','paused','form_not_released');
create type public.tracking_status as enum ('active','paused','archived');

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  preferred_language text not null default 'en',
  state_code text,
  district_code text,
  email_notifications_enabled boolean not null default true,
  daily_digest_enabled boolean not null default true,
  critical_change_emails_enabled boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.beneficiary_profiles (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  label text not null,
  relationship text not null default 'self',
  date_of_birth date,
  state_code text,
  district_code text,
  education_level text,
  employment_status text,
  income_band text,
  social_categories text[] not null default '{}',
  attributes jsonb not null default '{}'::jsonb,
  verification_state text not null default 'user_provided' check (verification_state in ('user_provided','verified','needs_update')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index beneficiary_profiles_user_idx on public.beneficiary_profiles(user_id);

create table public.categories (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  name text not null,
  description text,
  sort_order integer not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table public.opportunities (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  title text not null,
  summary text not null,
  description text,
  category_id uuid references public.categories(id),
  opportunity_type text not null check (opportunity_type in ('scheme','service','benefit','fee_waiver','camp','announcement','service_centre','other')),
  authority_name text,
  government_level text check (government_level in ('central','state','district','local','other')),
  state_code text,
  district_code text,
  publication_status public.opportunity_publication_status not null default 'draft',
  reliability_status public.opportunity_reliability not null default 'not_confirmed',
  lifecycle_status public.opportunity_lifecycle_status not null default 'upcoming',
  beneficiary_summary text,
  application_url text,
  official_contact jsonb not null default '{}'::jsonb,
  search_keywords text[] not null default '{}',
  metadata jsonb not null default '{}'::jsonb,
  published_at timestamptz,
  verified_at timestamptz,
  last_checked_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index opportunities_public_listing_idx on public.opportunities(publication_status, category_id, government_level, state_code);
create index opportunities_search_idx on public.opportunities using gin (to_tsvector('simple', coalesce(title,'') || ' ' || coalesce(summary,'') || ' ' || coalesce(description,'')));
create index opportunities_keywords_idx on public.opportunities using gin (search_keywords);

create table public.application_cycles (
  id uuid primary key default gen_random_uuid(),
  opportunity_id uuid not null references public.opportunities(id) on delete cascade,
  cycle_label text not null,
  status public.application_cycle_status not null default 'announced',
  announced_at timestamptz,
  application_opens_at timestamptz,
  application_closes_at timestamptz,
  application_url text,
  form_released boolean not null default false,
  source_note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (application_closes_at is null or application_opens_at is null or application_closes_at >= application_opens_at)
);
create index application_cycles_opportunity_idx on public.application_cycles(opportunity_id, application_opens_at desc);

create table public.eligibility_rules (
  id uuid primary key default gen_random_uuid(),
  opportunity_id uuid not null references public.opportunities(id) on delete cascade,
  version integer not null default 1,
  rules jsonb not null,
  effective_from date,
  effective_until date,
  is_current boolean not null default true,
  explanation text,
  created_at timestamptz not null default now(),
  unique(opportunity_id, version)
);

create table public.benefits (
  id uuid primary key default gen_random_uuid(),
  opportunity_id uuid not null references public.opportunities(id) on delete cascade,
  benefit_type text,
  amount numeric(14,2),
  currency_code char(3) not null default 'INR',
  description text not null,
  effective_from date,
  effective_until date,
  is_current boolean not null default true,
  created_at timestamptz not null default now()
);

create table public.required_documents (
  id uuid primary key default gen_random_uuid(),
  opportunity_id uuid not null references public.opportunities(id) on delete cascade,
  document_name text not null,
  is_mandatory boolean not null default true,
  notes text,
  created_at timestamptz not null default now()
);

create table public.official_sources (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  authority_name text,
  base_url text not null,
  source_type text not null check (source_type in ('api','website','rss','email_feed','pdf_repository','other')),
  government_level text,
  state_code text,
  district_code text,
  terms_url text,
  robots_checked_at timestamptz,
  access_notes text,
  is_active boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.source_endpoints (
  id uuid primary key default gen_random_uuid(),
  source_id uuid not null references public.official_sources(id) on delete cascade,
  endpoint_url text not null,
  collection_method text not null check (collection_method in ('api','rss','html','pdf_index','sitemap','manual')),
  schedule_minutes integer not null default 360 check (schedule_minutes >= 15),
  rate_limit_per_minute integer not null default 10 check (rate_limit_per_minute > 0),
  etag text,
  last_modified_header text,
  last_checked_at timestamptz,
  next_check_at timestamptz,
  is_enabled boolean not null default false,
  created_at timestamptz not null default now()
);

create table public.source_documents (
  id uuid primary key default gen_random_uuid(),
  source_id uuid not null references public.official_sources(id),
  endpoint_id uuid references public.source_endpoints(id),
  canonical_url text not null,
  title text,
  content_hash text,
  mime_type text,
  published_on date,
  fetched_at timestamptz not null default now(),
  extracted_text_location text,
  extraction_status text not null default 'pending',
  metadata jsonb not null default '{}'::jsonb,
  unique(source_id, canonical_url, content_hash)
);

create table public.opportunity_evidence (
  id uuid primary key default gen_random_uuid(),
  opportunity_id uuid not null references public.opportunities(id) on delete cascade,
  source_document_id uuid references public.source_documents(id),
  source_url text not null,
  evidence_type text not null,
  supports_fields text[] not null default '{}',
  excerpt text,
  published_on date,
  captured_at timestamptz not null default now(),
  is_primary boolean not null default false
);

create table public.verification_records (
  id uuid primary key default gen_random_uuid(),
  opportunity_id uuid not null references public.opportunities(id) on delete cascade,
  evidence_id uuid references public.opportunity_evidence(id),
  decision text not null check (decision in ('verified','not_confirmed','under_review','rejected')),
  field_name text,
  decision_reason text not null,
  decided_by uuid references auth.users(id),
  decided_at timestamptz not null default now()
);

create table public.opportunity_changes (
  id uuid primary key default gen_random_uuid(),
  opportunity_id uuid not null references public.opportunities(id) on delete cascade,
  change_type text not null,
  field_name text,
  old_value jsonb,
  new_value jsonb,
  effective_at timestamptz,
  evidence_id uuid references public.opportunity_evidence(id),
  created_at timestamptz not null default now()
);

create table public.saved_opportunities (
  user_id uuid not null references auth.users(id) on delete cascade,
  opportunity_id uuid not null references public.opportunities(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key(user_id, opportunity_id)
);

create table public.tracked_opportunities (
  user_id uuid not null references auth.users(id) on delete cascade,
  opportunity_id uuid not null references public.opportunities(id) on delete cascade,
  status public.tracking_status not null default 'active',
  notify_deadlines boolean not null default true,
  notify_changes boolean not null default true,
  notify_reopening boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key(user_id, opportunity_id)
);

create table public.user_notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  opportunity_id uuid references public.opportunities(id) on delete set null,
  notification_type text not null,
  title text not null,
  body text not null,
  delivery_channel text not null default 'in_app' check (delivery_channel in ('in_app','email')),
  scheduled_for timestamptz,
  sent_at timestamptz,
  read_at timestamptz,
  deduplication_key text,
  created_at timestamptz not null default now(),
  unique(user_id, deduplication_key)
);

create table public.user_submissions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users(id) on delete set null,
  opportunity_id uuid references public.opportunities(id) on delete set null,
  submission_type text not null check (submission_type in ('correction','missing_opportunity','broken_link','other')),
  message text not null,
  suggested_source_url text,
  status text not null default 'received' check (status in ('received','under_review','accepted','rejected')),
  created_at timestamptz not null default now()
);

create table public.admin_users (
  user_id uuid primary key references auth.users(id) on delete cascade,
  role text not null check (role in ('super_admin','reviewer','source_manager','support')),
  created_at timestamptz not null default now()
);

create table public.audit_logs (
  id uuid primary key default gen_random_uuid(),
  actor_user_id uuid references auth.users(id) on delete set null,
  action text not null,
  entity_type text not null,
  entity_id uuid,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create table public.source_check_runs (
  id uuid primary key default gen_random_uuid(),
  endpoint_id uuid not null references public.source_endpoints(id) on delete cascade,
  started_at timestamptz not null default now(),
  finished_at timestamptz,
  status text not null default 'running' check (status in ('running','success','failed','skipped')),
  http_status integer,
  documents_found integer not null default 0,
  documents_changed integer not null default 0,
  error_summary text
);

create table public.collection_jobs (
  id uuid primary key default gen_random_uuid(),
  source_document_id uuid references public.source_documents(id) on delete set null,
  job_type text not null,
  status text not null default 'queued' check (status in ('queued','processing','completed','failed','dead_letter')),
  attempts integer not null default 0,
  available_at timestamptz not null default now(),
  locked_at timestamptz,
  completed_at timestamptz,
  last_error text,
  payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create table public.collection_failures (
  id uuid primary key default gen_random_uuid(),
  job_id uuid references public.collection_jobs(id) on delete set null,
  endpoint_id uuid references public.source_endpoints(id) on delete set null,
  failure_type text not null,
  message text not null,
  occurred_at timestamptz not null default now()
);

create table public.worker_heartbeats (
  worker_name text primary key,
  last_seen_at timestamptz not null,
  status text not null,
  details jsonb not null default '{}'::jsonb
);

create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger profiles_updated_at before update on public.profiles for each row execute function public.set_updated_at();
create trigger beneficiary_profiles_updated_at before update on public.beneficiary_profiles for each row execute function public.set_updated_at();
create trigger opportunities_updated_at before update on public.opportunities for each row execute function public.set_updated_at();
create trigger application_cycles_updated_at before update on public.application_cycles for each row execute function public.set_updated_at();
create trigger tracked_opportunities_updated_at before update on public.tracked_opportunities for each row execute function public.set_updated_at();
create trigger official_sources_updated_at before update on public.official_sources for each row execute function public.set_updated_at();

alter table public.profiles enable row level security;
alter table public.beneficiary_profiles enable row level security;
alter table public.categories enable row level security;
alter table public.opportunities enable row level security;
alter table public.application_cycles enable row level security;
alter table public.eligibility_rules enable row level security;
alter table public.benefits enable row level security;
alter table public.required_documents enable row level security;
alter table public.official_sources enable row level security;
alter table public.source_endpoints enable row level security;
alter table public.source_documents enable row level security;
alter table public.opportunity_evidence enable row level security;
alter table public.verification_records enable row level security;
alter table public.opportunity_changes enable row level security;
alter table public.saved_opportunities enable row level security;
alter table public.tracked_opportunities enable row level security;
alter table public.user_notifications enable row level security;
alter table public.user_submissions enable row level security;
alter table public.admin_users enable row level security;
alter table public.audit_logs enable row level security;
alter table public.source_check_runs enable row level security;
alter table public.collection_jobs enable row level security;
alter table public.collection_failures enable row level security;
alter table public.worker_heartbeats enable row level security;

-- Public discovery is read-only. Draft and archived records never appear publicly.
create policy "Public can read active categories" on public.categories for select to anon, authenticated using (is_active = true);
create policy "Public can read published opportunities" on public.opportunities for select to anon, authenticated using (publication_status = 'published');
create policy "Public can read cycles for published opportunities" on public.application_cycles for select to anon, authenticated using (exists (select 1 from public.opportunities o where o.id = opportunity_id and o.publication_status = 'published'));
create policy "Public can read rules for published opportunities" on public.eligibility_rules for select to anon, authenticated using (exists (select 1 from public.opportunities o where o.id = opportunity_id and o.publication_status = 'published'));
create policy "Public can read benefits for published opportunities" on public.benefits for select to anon, authenticated using (exists (select 1 from public.opportunities o where o.id = opportunity_id and o.publication_status = 'published'));
create policy "Public can read documents for published opportunities" on public.required_documents for select to anon, authenticated using (exists (select 1 from public.opportunities o where o.id = opportunity_id and o.publication_status = 'published'));
create policy "Public can read evidence links for published opportunities" on public.opportunity_evidence for select to anon, authenticated using (exists (select 1 from public.opportunities o where o.id = opportunity_id and o.publication_status = 'published'));
create policy "Public can read change history for published opportunities" on public.opportunity_changes for select to anon, authenticated using (exists (select 1 from public.opportunities o where o.id = opportunity_id and o.publication_status = 'published'));

create policy "Users can read own profile" on public.profiles for select to authenticated using ((select auth.uid()) = id);
create policy "Users can create own profile" on public.profiles for insert to authenticated with check ((select auth.uid()) = id);
create policy "Users can update own profile" on public.profiles for update to authenticated using ((select auth.uid()) = id) with check ((select auth.uid()) = id);

create policy "Users manage own beneficiary profiles" on public.beneficiary_profiles for all to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "Users read own saved opportunities" on public.saved_opportunities for select to authenticated using ((select auth.uid()) = user_id);
create policy "Users save own opportunities" on public.saved_opportunities for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "Users unsave own opportunities" on public.saved_opportunities for delete to authenticated using ((select auth.uid()) = user_id);
create policy "Users read own tracked opportunities" on public.tracked_opportunities for select to authenticated using ((select auth.uid()) = user_id);
create policy "Users manage own tracked opportunities" on public.tracked_opportunities for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "Users update own tracking preferences" on public.tracked_opportunities for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "Users stop own tracking" on public.tracked_opportunities for delete to authenticated using ((select auth.uid()) = user_id);
create policy "Users read own notifications" on public.user_notifications for select to authenticated using ((select auth.uid()) = user_id);
create policy "Users update own notifications" on public.user_notifications for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "Users submit feedback" on public.user_submissions for insert to authenticated with check ((user_id is null or (select auth.uid()) = user_id));
create policy "Users read own submissions" on public.user_submissions for select to authenticated using ((select auth.uid()) = user_id);

-- Internal collection, verification and administration tables are intentionally inaccessible to browser roles.
revoke all on public.official_sources, public.source_endpoints, public.source_documents, public.verification_records, public.admin_users, public.audit_logs, public.source_check_runs, public.collection_jobs, public.collection_failures, public.worker_heartbeats from anon, authenticated;
revoke all on public.profiles, public.beneficiary_profiles, public.categories, public.opportunities, public.application_cycles, public.eligibility_rules, public.benefits, public.required_documents, public.opportunity_evidence, public.opportunity_changes, public.saved_opportunities, public.tracked_opportunities, public.user_notifications, public.user_submissions from anon, authenticated;

grant select on public.categories, public.opportunities, public.application_cycles, public.eligibility_rules, public.benefits, public.required_documents, public.opportunity_evidence, public.opportunity_changes to anon, authenticated;
grant select, insert, update on public.profiles to authenticated;
grant select, insert, update, delete on public.beneficiary_profiles to authenticated;
grant select, insert, delete on public.saved_opportunities to authenticated;
grant select, insert, update, delete on public.tracked_opportunities to authenticated;
grant select, update on public.user_notifications to authenticated;
grant select, insert on public.user_submissions to authenticated;
grant all on all tables in schema public to service_role;
grant usage on schema public to anon, authenticated;
grant usage on schema public to service_role;

insert into public.categories (slug, name, description, sort_order) values
('students','Students','Scholarships, education support, fee waivers and student services.',1),
('agriculture','Agriculture','Farmer support, agricultural services and rural opportunities.',2),
('employment','Employment','Jobs, skills, training and livelihood opportunities.',3),
('business','Business','MSME, startup, self-employment and business support.',4),
('public-services','Public services','Citizen services, authorised centres and public assistance.',5),
('health','Health','Public health services, camps and assistance.',6),
('women-and-family','Women & family','Family, women and child welfare opportunities.',7),
('senior-citizens','Senior citizens','Benefits and services for older adults.',8)
on conflict (slug) do nothing;
