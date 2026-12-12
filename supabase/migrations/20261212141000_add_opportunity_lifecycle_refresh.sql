-- Refresh application-cycle and opportunity lifecycle states without deleting identities.
-- This function is intentionally explicit: permanent availability is never expired
-- because an application cycle or closing date is absent.
create or replace function public.refresh_opportunity_lifecycle(p_as_of timestamptz default now())
returns table(cycles_updated integer, opportunities_updated integer)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_cycles_updated integer := 0;
  v_opportunities_updated integer := 0;
begin
  if p_as_of is null then
    raise exception 'p_as_of cannot be null';
  end if;

  update public.application_cycles ac
  set status = case
      when ac.application_opens_at is not null and ac.application_opens_at > p_as_of
        then 'upcoming'::public.application_cycle_status
      when ac.application_closes_at is not null and ac.application_closes_at < p_as_of
        then 'deadline_passed'::public.application_cycle_status
      when (ac.application_opens_at is null or ac.application_opens_at <= p_as_of)
        and (ac.application_closes_at is null or ac.application_closes_at >= p_as_of)
        and (ac.application_opens_at is not null or ac.application_closes_at is not null)
        then 'open'::public.application_cycle_status
      else ac.status
    end,
    updated_at = p_as_of
  where ac.status in ('announced','upcoming','open')
    and (
      (ac.application_opens_at is not null and ac.application_opens_at > p_as_of)
      or (ac.application_closes_at is not null and ac.application_closes_at < p_as_of)
      or (
        (ac.application_opens_at is null or ac.application_opens_at <= p_as_of)
        and (ac.application_closes_at is null or ac.application_closes_at >= p_as_of)
        and (ac.application_opens_at is not null or ac.application_closes_at is not null)
      )
    );
  get diagnostics v_cycles_updated = row_count;

  update public.opportunities o
  set lifecycle_status = case
      when o.availability_status = 'discontinued' then 'discontinued'::public.opportunity_lifecycle_status
      when o.availability_status = 'temporarily_paused' then 'paused'::public.opportunity_lifecycle_status
      when o.availability_status = 'ended' then 'closed'::public.opportunity_lifecycle_status
      when o.availability_model = 'permanent' and o.availability_status = 'ongoing'
        then 'open'::public.opportunity_lifecycle_status
      when o.availability_model = 'limited_period'
        and o.valid_until is not null and o.valid_until < p_as_of::date
        then 'closed'::public.opportunity_lifecycle_status
      when o.availability_model in ('recurring','limited_period','one_time')
        then case latest_cycle.status
          when 'open' then 'open'::public.opportunity_lifecycle_status
          when 'upcoming' then 'upcoming'::public.opportunity_lifecycle_status
          when 'announced' then 'upcoming'::public.opportunity_lifecycle_status
          when 'form_not_released' then 'form_not_released'::public.opportunity_lifecycle_status
          when 'paused' then 'paused'::public.opportunity_lifecycle_status
          when 'deadline_passed' then 'deadline_passed'::public.opportunity_lifecycle_status
          when 'closed' then 'closed'::public.opportunity_lifecycle_status
          else case
            when o.availability_model = 'recurring' then 'upcoming'::public.opportunity_lifecycle_status
            else o.lifecycle_status
          end
        end
      else o.lifecycle_status
    end,
    updated_at = p_as_of
  from lateral (
    select ac.status
    from public.application_cycles ac
    where ac.opportunity_id = o.id
    order by coalesce(ac.application_opens_at, ac.announced_at, ac.created_at) desc,
             ac.created_at desc
    limit 1
  ) as latest_cycle
  where o.publication_status = 'published'
    and o.lifecycle_status is distinct from case
      when o.availability_status = 'discontinued' then 'discontinued'::public.opportunity_lifecycle_status
      when o.availability_status = 'temporarily_paused' then 'paused'::public.opportunity_lifecycle_status
      when o.availability_status = 'ended' then 'closed'::public.opportunity_lifecycle_status
      when o.availability_model = 'permanent' and o.availability_status = 'ongoing'
        then 'open'::public.opportunity_lifecycle_status
      when o.availability_model = 'limited_period'
        and o.valid_until is not null and o.valid_until < p_as_of::date
        then 'closed'::public.opportunity_lifecycle_status
      when o.availability_model in ('recurring','limited_period','one_time')
        then case latest_cycle.status
          when 'open' then 'open'::public.opportunity_lifecycle_status
          when 'upcoming' then 'upcoming'::public.opportunity_lifecycle_status
          when 'announced' then 'upcoming'::public.opportunity_lifecycle_status
          when 'form_not_released' then 'form_not_released'::public.opportunity_lifecycle_status
          when 'paused' then 'paused'::public.opportunity_lifecycle_status
          when 'deadline_passed' then 'deadline_passed'::public.opportunity_lifecycle_status
          when 'closed' then 'closed'::public.opportunity_lifecycle_status
          else case
            when o.availability_model = 'recurring' then 'upcoming'::public.opportunity_lifecycle_status
            else o.lifecycle_status
          end
        end
      else o.lifecycle_status
    end;
  get diagnostics v_opportunities_updated = row_count;

  return query select v_cycles_updated, v_opportunities_updated;
end;
$$;

revoke all on function public.refresh_opportunity_lifecycle(timestamptz) from public, anon, authenticated;
grant execute on function public.refresh_opportunity_lifecycle(timestamptz) to service_role;

comment on function public.refresh_opportunity_lifecycle(timestamptz) is
  'Refreshes published opportunity and application-cycle lifecycle states. Does not delete records, create cycles, infer permanent status, or publish unverified records.';
