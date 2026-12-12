create unique index if not exists user_notifications_deduplication_key_uidx
on public.user_notifications(deduplication_key)
where deduplication_key is not null;

create or replace function private.notify_tracked_users_after_verified_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  opportunity_title text;
  notify_title text;
  notify_body text;
  dedupe text;
begin
  if new.decision <> 'verified' then
    return new;
  end if;

  select o.title into opportunity_title
  from public.opportunities o
  where o.id = new.opportunity_id;

  if opportunity_title is null then
    return new;
  end if;

  notify_title := 'Verified update: ' || opportunity_title;
  notify_body := case
    when new.field_name is not null
      then 'A reviewer verified an update to ' || replace(new.field_name, '_', ' ') || '. Review the latest details and source evidence.'
    else 'A reviewer verified an update to this opportunity. Review the latest details and source evidence.'
  end;

  dedupe := 'verified-review:' || new.id::text;

  insert into public.user_notifications(
    user_id, opportunity_id, notification_type, title, body,
    delivery_channel, deduplication_key
  )
  select
    t.user_id,
    new.opportunity_id,
    'verified_opportunity_update',
    notify_title,
    notify_body,
    'in_app',
    dedupe || ':' || t.user_id::text
  from public.tracked_opportunities t
  where t.opportunity_id = new.opportunity_id
    and t.status = 'active'
    and (
      (new.field_name ilike '%deadline%' and t.notify_deadlines)
      or (new.field_name ilike '%cycle%' and t.notify_reopening)
      or (new.field_name ilike '%reopen%' and t.notify_reopening)
      or (
        coalesce(new.field_name,'') not ilike '%deadline%'
        and coalesce(new.field_name,'') not ilike '%cycle%'
        and coalesce(new.field_name,'') not ilike '%reopen%'
        and t.notify_changes
      )
    )
  on conflict (deduplication_key) where deduplication_key is not null do nothing;

  return new;
end;
$function$;

drop trigger if exists verification_records_notify_tracked_users on public.verification_records;
create trigger verification_records_notify_tracked_users
after insert on public.verification_records
for each row execute function private.notify_tracked_users_after_verified_change();

revoke all on function private.notify_tracked_users_after_verified_change() from public, anon, authenticated;
