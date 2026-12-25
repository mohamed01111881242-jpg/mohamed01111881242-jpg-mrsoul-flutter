-- Authorization and direct-write regression tests. Use a disposable project or transaction.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000000',true);
do $$ begin
  begin perform * from public.admin_get_dispatchable_orders(); raise exception 'FAIL_ADMIN_READ'; exception when others then if sqlerrm='FAIL_ADMIN_READ' then raise; end if; if sqlerrm not like '%غير مصرح%' then raise exception 'Unexpected admin rejection: %',sqlerrm; end if; end;
end $$;
do $$ begin
  begin perform * from public.courier_get_my_delivery_jobs(); raise exception 'FAIL_COURIER_READ'; exception when others then if sqlerrm='FAIL_COURIER_READ' then raise; end if; if sqlerrm not like '%حساب مندوب منصة نشط%' then raise exception 'Unexpected courier rejection: %',sqlerrm; end if; end;
end $$;
do $ begin
  begin perform * from public.courier_record_gps_sample('00000000-0000-0000-0000-000000000000'::uuid,30.2,31.4); raise exception 'FAIL_GPS'; exception when others then if sqlerrm='FAIL_GPS' then raise; end if; if sqlerrm not like '%حساب مندوب منصة نشط%' then raise exception 'Unexpected GPS rejection: %',sqlerrm; end if; end;
end $;
select current_user test_role,
 has_table_privilege(current_user,'public.delivery_jobs','UPDATE') direct_job_update,
 has_table_privilege(current_user,'public.delivery_jobs','INSERT') direct_job_insert,
 has_table_privilege(current_user,'public.delivery_stops','UPDATE') direct_stop_update,
 has_table_privilege(current_user,'public.courier_ledger','INSERT') direct_ledger_insert,
 has_table_privilege(current_user,'public.courier_debt_payments','INSERT') direct_debt_payment_insert,
 has_function_privilege(current_user,'public.courier_start_delivery(uuid,numeric,numeric,numeric)','EXECUTE') courier_rpc,
 has_function_privilege(current_user,'public.admin_dispatch_pharmacy_order(uuid,uuid,uuid[])','EXECUTE') admin_rpc;
rollback;
