begin;

do $$
declare
  v_function oid;
  v_event_check text;
  v_function_source text;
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

  select pg_get_functiondef(v_function) into v_function_source;
  if position('Africa/Cairo' in v_function_source)=0
     or position('11:00' in v_function_source)=0
     or position('13:00' in v_function_source)=0
     or position('17:00' in v_function_source)=0
     or position('21:00' in v_function_source)=0 then
    raise exception 'Cairo Thursday reminder slots are incomplete';
  end if;

  if position('commission_ledger' in v_function_source)=0
     or position('courier_ledger' in v_function_source)=0
     or position('weekly-settlement-' in v_function_source)=0 then
    raise exception 'provider/courier receivable or deduplication logic is missing';
  end if;

  if position('insert into public.notifications' in lower(v_function_source))=0
     or position('insert into public.commission_ledger' in lower(v_function_source))>0
     or position('insert into public.courier_ledger' in lower(v_function_source))>0 then
    raise exception 'reminder function must enqueue notices only, not post financial entries';
  end if;

  if exists(select 1 from cron.job where jobname='mawedak-weekly-settlement-reminders') then
    raise exception 'weekly settlement cron must remain disabled until push/device readiness is confirmed';
  end if;
end;
$$;

rollback;
