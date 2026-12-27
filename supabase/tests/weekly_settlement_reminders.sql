begin;

do $$
declare
  v_function oid;
  v_event_check text;
begin
  select p.oid into v_function
  from pg_proc p
  join pg_namespace n on n.oid=p.pronamespace
  where n.nspname='public'
    and p.proname='enqueue_due_weekly_settlement_reminders'
    and pg_get_function_identity_arguments(p.oid)='';

  if v_function is null then
    raise exception 'weekly settlement reminder function is missing';
  end if;

  if has_function_privilege('anon',v_function,'EXECUTE')
     or has_function_privilege('authenticated',v_function,'EXECUTE') then
    raise exception 'weekly settlement reminder function is exposed to client roles';
  end if;

  if not has_function_privilege('service_role',v_function,'EXECUTE') then
    raise exception 'service_role cannot execute weekly settlement reminder function';
  end if;

  select pg_get_constraintdef(c.oid) into v_event_check
  from pg_constraint c
  where c.conrelid='public.notifications'::regclass
    and c.conname='notifications_event_type_check';

  if v_event_check is null or position('weekly_settlement_reminder' in v_event_check)=0 then
    raise exception 'weekly settlement reminder event type is not allowed';
  end if;
end;
$$;

rollback;
