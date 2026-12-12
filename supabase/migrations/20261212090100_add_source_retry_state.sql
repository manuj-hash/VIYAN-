-- Persist source-level failure state so broken endpoints back off instead of retrying every run.
alter table public.source_endpoints
  add column if not exists retry_count integer not null default 0 check (retry_count >= 0),
  add column if not exists last_error text,
  add column if not exists last_error_at timestamptz;
