-- Store same-origin links found on reviewed official directory pages.
-- Discovered links are review candidates only; they never become active endpoints automatically.
create table if not exists public.source_link_candidates (
  id uuid primary key default gen_random_uuid(),
  source_id uuid not null references public.official_sources(id) on delete cascade,
  source_document_id uuid references public.source_documents(id) on delete set null,
  discovered_url text not null,
  canonical_url text not null,
  link_text text,
  discovery_method text not null default 'same_origin_html_anchor',
  review_status text not null default 'pending_review'
    check (review_status in ('pending_review','approved','rejected','duplicate','restricted')),
  reviewed_by uuid references auth.users(id),
  reviewed_at timestamptz,
  review_notes text,
  created_at timestamptz not null default now(),
  unique(source_id, canonical_url)
);
create index if not exists source_link_candidates_review_idx
  on public.source_link_candidates(review_status, created_at desc);
create index if not exists source_link_candidates_source_idx
  on public.source_link_candidates(source_id);

alter table public.source_link_candidates enable row level security;
revoke all on public.source_link_candidates from anon, authenticated;
grant select, update on public.source_link_candidates to authenticated;
create policy "Source managers review discovered source links"
on public.source_link_candidates for select to authenticated
using (private.has_admin_role(array['super_admin','reviewer','source_manager']));
create policy "Source managers update discovered source links"
on public.source_link_candidates for update to authenticated
using (private.has_admin_role(array['super_admin','source_manager']))
with check (private.has_admin_role(array['super_admin','source_manager']));

grant all on public.source_link_candidates to service_role;
