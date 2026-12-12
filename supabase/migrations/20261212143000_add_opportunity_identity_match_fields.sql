-- Link new evidence candidates to likely existing opportunity identities.
-- Matching is advisory only: it never auto-rejects, merges or publishes a candidate.

alter table public.opportunity_candidates
  add column if not exists matched_opportunity_id uuid
    references public.opportunities(id) on delete set null,
  add column if not exists possible_duplicate_candidate_id uuid
    references public.opportunity_candidates(id) on delete set null,
  add column if not exists identity_match_type text
    check (identity_match_type in ('existing_opportunity','existing_candidate')),
  add column if not exists identity_match_score numeric(4,3)
    check (identity_match_score is null or (identity_match_score >= 0 and identity_match_score <= 1)),
  add column if not exists identity_match_reason text,
  add column if not exists identity_match_checked_at timestamptz;

create index if not exists opportunity_candidates_matched_opportunity_idx
  on public.opportunity_candidates(matched_opportunity_id)
  where matched_opportunity_id is not null;

create index if not exists opportunity_candidates_possible_duplicate_idx
  on public.opportunity_candidates(possible_duplicate_candidate_id)
  where possible_duplicate_candidate_id is not null;

grant select, update on public.opportunity_candidates to service_role;
