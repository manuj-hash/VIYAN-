-- Preview/demo records must never appear in public discovery.
-- Keep the historical seed migration intact and correct its resulting state here.
update public.opportunities
set publication_status = 'archived',
    reliability_status = 'not_confirmed',
    lifecycle_status = 'closed',
    updated_at = now()
where metadata ->> 'demo_record' = 'true'
  and publication_status <> 'archived';
