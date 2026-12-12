-- Preserve provenance for bounded multi-level directory discoveries.
-- All rows remain review candidates; these fields never activate endpoints.
alter table public.source_link_candidates
  add column if not exists discovered_from_url text,
  add column if not exists discovery_depth integer
    check (discovery_depth is null or discovery_depth between 0 and 4);

create index if not exists source_link_candidates_discovery_depth_idx
  on public.source_link_candidates(source_id, discovery_depth, created_at desc);
