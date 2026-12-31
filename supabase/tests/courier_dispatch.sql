-- Authorization and direct-write regression tests. Run after courier migrations in a disposable project or rollback transaction.
begin;

-- Courier profile classification is part of the dispatch authorization contract.
do $test$ declare v_check text; begin
  if not exists (
    select 1 from information_schema.columns
    where table_schema='public' and table_name='profiles' and column_name='courier_kind'
  ) then
    raise exception 'profiles.courier_kind is missing.';
  end if;
  select pg_get_constraintdef(c.oid) into v_check
  from pg_constraint c
  where c.conrelid='public.profiles'::regclass
    and c.conname='profiles_courier_kind_role_check';
  if v_check is null
    or v_check not like '%platform%'
    or v_check not like '%pharmacy%'
    or v_check not like '%account_role%' then
    raise exception 'Courier-kind role constraint is missing or incomplete: %',v_check;
  end if;
end $test$;

set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000000',true);

do $test$ begin
  begin perform * from public.admin_get_dispatchable_orders(); raise exception 'FAIL_ADMIN_READ';
  exception when others then if sqlerrm='FAIL_ADMIN_READ' then raise; end if; if sqlerrm not like '%غير مصرح%' then raise exception 'Unexpected admin rejection: %',sqlerrm; end if; end;
end $test$;
do $test$ begin
  begin perform * from public.courier_get_my_delivery_jobs(); raise exception 'FAIL_COURIER_READ';
  exception when others then if sqlerrm='FAIL_COURIER_READ' then raise; end if; if sqlerrm not like '%حساب مندوب منصة نشط%' then raise exception 'Unexpected courier rejection: %',sqlerrm; end if; end;
end $test$;
do $test$ begin
  begin perform * from public.courier_record_gps_sample('00000000-0000-0000-0000-000000000000'::uuid,30.2,31.4); raise exception 'FAIL_GPS';
  exception when others then if sqlerrm='FAIL_GPS' then raise; end if; if sqlerrm not like '%حساب مندوب منصة نشط%' then raise exception 'Unexpected GPS rejection: %',sqlerrm; end if; end;
end $test$;
do $test$ begin
  begin perform * from public.pharmacy_get_my_accepted_orders(); raise exception 'FAIL_PHARMACY_READY_LIST';
  exception when others then if sqlerrm='FAIL_PHARMACY_READY_LIST' then raise; end if; if sqlerrm not like '%حساب صيدلية مفعّل%' then raise exception 'Unexpected pharmacy ready-list rejection: %',sqlerrm; end if; end;
end $test$;
do $test$ begin
  begin perform * from public.pharmacy_mark_quote_ready('00000000-0000-0000-0000-000000000000'::uuid); raise exception 'FAIL_PHARMACY_READY';
  exception when others then if sqlerrm='FAIL_PHARMACY_READY' then raise; end if; if sqlerrm not like '%حساب صيدلية نشط%' then raise exception 'Unexpected pharmacy ready rejection: %',sqlerrm; end if; end;
end $test$;
do $test$ declare v_check text; begin
  select pg_get_constraintdef(c.oid) into v_check
  from pg_constraint c where c.conrelid='public.notifications'::regclass and c.conname='notifications_event_type_check';
  if v_check is null or v_check not like '%pharmacy_quote_requested%' or v_check not like '%delivery_job_assigned%' or v_check not like '%delivery_completed%' then
    raise exception 'Notification event constraint is missing pharmacy/courier event types.';
  end if;
end $test$;

select current_user test_role,
 has_table_privilege(current_user,'public.delivery_jobs','UPDATE') direct_job_update,
 has_table_privilege(current_user,'public.delivery_jobs','INSERT') direct_job_insert,
 has_table_privilege(current_user,'public.delivery_stops','UPDATE') direct_stop_update,
 has_table_privilege(current_user,'public.courier_ledger','INSERT') direct_ledger_insert,
 has_table_privilege(current_user,'public.courier_debt_payments','INSERT') direct_debt_payment_insert,
 has_table_privilege(current_user,'public.delivery_gps_samples','SELECT') direct_gps_read,
 has_table_privilege(current_user,'public.delivery_gps_samples','INSERT') direct_gps_insert,
 has_table_privilege(current_user,'public.pharmacy_quotes','UPDATE') direct_quote_update,
 has_function_privilege(current_user,'public.courier_start_delivery(uuid,numeric,numeric,numeric)','EXECUTE') old_client_distance_rpc,
 has_function_privilege(current_user,'public.courier_start_delivery_server(uuid,uuid,numeric,numeric,numeric)','EXECUTE') service_only_route_rpc,
 has_function_privilege(current_user,'public.courier_record_gps_sample(uuid,numeric,numeric)','EXECUTE') gps_rpc,
 has_function_privilege(current_user,'public.pharmacy_mark_quote_ready(uuid)','EXECUTE') pharmacy_ready_rpc,
 has_function_privilege(current_user,'public.patient_request_pharmacy_delivery(uuid,text,text)','EXECUTE') legacy_delivery_rpc,
 has_function_privilege(current_user,'public.patient_request_pharmacy_delivery(uuid,text,text,numeric,numeric)','EXECUTE') coordinate_delivery_rpc,
 has_function_privilege(current_user,'public.admin_dispatch_pharmacy_order(uuid,uuid,uuid[])','EXECUTE') admin_dispatch_rpc,
 has_function_privilege(current_user,'public.admin_get_courier_financials()','EXECUTE') financial_summary_rpc;
rollback;
