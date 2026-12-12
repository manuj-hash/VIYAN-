-- Preserve ongoing and recurring opportunities independently from application deadlines.
-- A missing closing date is not evidence that an opportunity is permanent.
alter table public.opportunities
  add column if not exists availability_model text not null default 'unknown'
    check (availability_model in ('permanent','recurring','limited_period','one_time','unknown')),
  add column if not exists availability_status text not null default 'unknown'
    check (availability_status in ('ongoing','temporarily_paused','ended','discontinued','unknown')),
  add column if not exists application_mode text not null default 'unknown'
    check (application_mode in ('continuous','seasonal','periodic','not_applicable','unknown')),
  add column if not exists valid_from date,
  add column if not exists valid_until date,
  add column if not exists availability_checked_at timestamptz,
  add column if not exists availability_review_days integer not null default 30
    check (availability_review_days between 1 and 365),
  add column if not exists continuity_basis text;

alter table public.opportunities
  add constraint opportunities_validity_dates_check
  check (valid_until is null or valid_from is null or valid_until >= valid_from);

create index if not exists opportunities_active_availability_idx
  on public.opportunities(publication_status, availability_status, availability_model);

create index if not exists opportunities_valid_until_idx
  on public.opportunities(valid_until)
  where valid_until is not null and publication_status = 'published';

comment on column public.opportunities.availability_model is
  'Permanent, recurring, limited-period, one-time, or unknown. Never infer permanent solely from a missing deadline.';
comment on column public.opportunities.availability_status is
  'Current official availability state. Ongoing records remain discoverable without an application closing date.';
comment on column public.opportunities.application_mode is
  'Whether applications are continuous, seasonal, periodic, not applicable, or unknown.';
comment on column public.opportunities.continuity_basis is
  'Evidence-backed reason for classifying an opportunity as permanent or recurring.';
