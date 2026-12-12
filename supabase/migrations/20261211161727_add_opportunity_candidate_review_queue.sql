create table if not exists public.opportunity_candidates (
  id uuid primary key default gen_random_uuid(),
  source_document_id uuid not null references public.source_documents(id) on delete cascade,
  candidate_type text not null default 'scheme',
  title text not null,
  summary text,
  candidate_payload jsonb not null default '{}'::jsonb,
  detection_method text not null default 'deterministic_rules',
  confidence numeric(4,3) not null default 0.500 check (confidence >= 0 and confidence <= 1),
  review_status text not null default 'pending_review'
    check (review_status in ('pending_review','accepted','rejected','duplicate','needs_more_data')),
  reviewed_by uuid references auth.users(id),
  reviewed_at timestamptz,
  review_notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (source_document_id, title)
);

alter table public.opportunity_candidates enable row level security;
create index if not exists opportunity_candidates_review_status_idx
  on public.opportunity_candidates(review_status, created_at desc);
create index if not exists opportunity_candidates_source_document_idx
  on public.opportunity_candidates(source_document_id);

grant select, update on public.opportunity_candidates to authenticated;

drop policy if exists "Reviewers read opportunity candidates" on public.opportunity_candidates;
create policy "Reviewers read opportunity candidates"
on public.opportunity_candidates for select to authenticated
using (private.has_admin_role(array['super_admin','reviewer','source_manager']));

drop policy if exists "Reviewers update opportunity candidates" on public.opportunity_candidates;
create policy "Reviewers update opportunity candidates"
on public.opportunity_candidates for update to authenticated
using (private.has_admin_role(array['super_admin','reviewer']))
with check (private.has_admin_role(array['super_admin','reviewer']));

drop trigger if exists opportunity_candidates_updated_at on public.opportunity_candidates;
create trigger opportunity_candidates_updated_at
before update on public.opportunity_candidates
for each row execute function public.set_updated_at();
