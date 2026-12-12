create or replace function private.guard_opportunity_publication()
returns trigger
language plpgsql
set search_path = ''
as $function$
declare
  latest_decision text;
  has_evidence boolean;
begin
  if new.publication_status = 'published'::public.opportunity_publication_status then
    select exists (
      select 1
      from public.opportunity_evidence e
      where e.opportunity_id = new.id
    ) into has_evidence;

    select v.decision
    into latest_decision
    from public.verification_records v
    where v.opportunity_id = new.id
    order by v.decided_at desc, v.id desc
    limit 1;

    if not has_evidence then
      raise exception 'Cannot publish an opportunity without linked source evidence.';
    end if;

    if latest_decision is distinct from 'verified' then
      raise exception 'Cannot publish unless the latest review decision is verified.';
    end if;

    if new.reliability_status <> 'verified'::public.opportunity_reliability then
      raise exception 'Published opportunities must have verified reliability status.';
    end if;
  end if;

  return new;
end;
$function$;

drop trigger if exists opportunities_guard_publication on public.opportunities;
create trigger opportunities_guard_publication
before insert or update of publication_status, reliability_status
on public.opportunities
for each row execute function private.guard_opportunity_publication();

create or replace function private.audit_opportunity_publication()
returns trigger
language plpgsql
set search_path = ''
as $function$
begin
  if old.publication_status is distinct from new.publication_status then
    insert into public.audit_logs(actor_user_id, action, entity_type, entity_id, details)
    values (
      (select auth.uid()),
      'opportunity_publication_status_changed',
      'opportunity',
      new.id,
      jsonb_build_object(
        'old_status', old.publication_status,
        'new_status', new.publication_status,
        'reliability_status', new.reliability_status
      )
    );
  end if;
  return new;
end;
$function$;

drop trigger if exists opportunities_audit_publication on public.opportunities;
create trigger opportunities_audit_publication
after update of publication_status on public.opportunities
for each row execute function private.audit_opportunity_publication();

revoke all on function private.guard_opportunity_publication() from public, anon, authenticated;
revoke all on function private.audit_opportunity_publication() from public, anon, authenticated;
