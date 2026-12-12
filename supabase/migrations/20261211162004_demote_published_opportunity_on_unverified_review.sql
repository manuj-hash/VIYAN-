create or replace function private.demote_opportunity_on_unverified_review()
returns trigger
language plpgsql
set search_path = ''
as $function$
begin
  if new.decision <> 'verified' then
    update public.opportunities
    set publication_status = 'in_review',
        reliability_status = case
          when new.decision = 'not_confirmed' then 'not_confirmed'::public.opportunity_reliability
          else 'under_review'::public.opportunity_reliability
        end
    where id = new.opportunity_id
      and publication_status = 'published';
  end if;
  return new;
end;
$function$;

drop trigger if exists verification_records_demote_publication on public.verification_records;
create trigger verification_records_demote_publication
after insert on public.verification_records
for each row execute function private.demote_opportunity_on_unverified_review();

revoke all on function private.demote_opportunity_on_unverified_review() from public, anon, authenticated;
