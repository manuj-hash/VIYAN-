create or replace function private.audit_verification_record()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  insert into public.audit_logs(actor_user_id,action,entity_type,entity_id,details)
  values (
    new.decided_by,
    'opportunity_verification_decision',
    'opportunity',
    new.opportunity_id,
    jsonb_build_object(
      'verification_record_id',new.id,
      'evidence_id',new.evidence_id,
      'decision',new.decision,
      'field_name',new.field_name,
      'decision_reason',new.decision_reason
    )
  );
  return new;
end;
$function$;

drop trigger if exists verification_records_audit on public.verification_records;
create trigger verification_records_audit
after insert on public.verification_records
for each row execute function private.audit_verification_record();

revoke all on function private.audit_verification_record() from public, anon, authenticated;
