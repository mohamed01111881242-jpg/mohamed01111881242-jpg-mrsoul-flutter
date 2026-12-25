-- Server/trigger SECURITY DEFINER functions must have an empty search_path and no client EXECUTE grant.
begin;

do $test$
declare
  r record;
  v_count integer:=0;
begin
  for r in
    select p.oid::regprocedure as signature,p.proconfig,
      has_function_privilege('anon',p.oid,'EXECUTE') as anon_exec,
      has_function_privilege('authenticated',p.oid,'EXECUTE') as auth_exec,
      has_function_privilege('service_role',p.oid,'EXECUTE') as service_exec
    from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public'
      and p.proname in (
        'audit_commission_settings','audit_notification_settings',
        'enqueue_appointment_notifications','enqueue_due_appointment_reminders',
        'enqueue_follow_up_notice','record_clinic_commission','record_pharmacy_commissions'
      )
  loop
    v_count:=v_count+1;
    if not (coalesce(r.proconfig,'{}'::text[]) @> array['search_path=""']) then
      raise exception 'Function % does not have an empty search_path.',r.signature;
    end if;
    if r.anon_exec or r.auth_exec or not r.service_exec then
      raise exception 'Function % has an unexpected EXECUTE ACL.',r.signature;
    end if;
  end loop;

  if v_count<>7 then
    raise exception 'Expected all seven server/trigger functions, found %.',v_count;
  end if;
end
$test$;

rollback;
