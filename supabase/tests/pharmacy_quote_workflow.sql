-- Permission and authorization regression tests. Run in a disposable project or transaction.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000000',true);

do $test$ begin
  begin
    perform * from public.patient_request_pharmacy_delivery(
      '00000000-0000-0000-0000-000000000000'::uuid,'عنوان تجريبي','العبور',30.2,31.4
    );
    raise exception 'FAIL_UNEXPECTED_PATIENT_SUCCESS';
  exception when others then
    if sqlerrm='FAIL_UNEXPECTED_PATIENT_SUCCESS' then raise; end if;
    if sqlerrm not like '%حساب مريض نشط%' then raise exception 'Unexpected patient rejection: %',sqlerrm; end if;
  end;
end $test$;

do $test$ begin
  begin
    perform * from public.pharmacy_get_my_pending_quotes();
    raise exception 'FAIL_UNEXPECTED_PHARMACY_SUCCESS';
  exception when others then
    if sqlerrm='FAIL_UNEXPECTED_PHARMACY_SUCCESS' then raise; end if;
    if sqlerrm not like '%حساب صيدلية مفعّل%' then raise exception 'Unexpected pharmacy rejection: %',sqlerrm; end if;
  end;
end $test$;

do $test$ begin
  begin
    perform * from public.pharmacy_submit_quote('00000000-0000-0000-0000-000000000000'::uuid,'[]'::jsonb);
    raise exception 'FAIL_UNEXPECTED_PHARMACY_SUBMIT';
  exception when others then
    if sqlerrm='FAIL_UNEXPECTED_PHARMACY_SUBMIT' then raise; end if;
    if sqlerrm not like '%حساب صيدلية نشط%' then raise exception 'Unexpected quote rejection: %',sqlerrm; end if;
  end;
end $test$;

do $test$ begin
  begin
    perform * from public.patient_approve_pharmacy_split('00000000-0000-0000-0000-000000000000'::uuid,array['00000000-0000-0000-0000-000000000000'::uuid],false);
    raise exception 'FAIL_UNEXPECTED_SPLIT_APPROVAL';
  exception when others then
    if sqlerrm='FAIL_UNEXPECTED_SPLIT_APPROVAL' then raise; end if;
    if sqlerrm not like '%حساب مريض نشط%' then raise exception 'Unexpected split approval rejection: %',sqlerrm; end if;
  end;
end $test$;

select current_user as test_role,
  has_table_privilege(current_user,'public.pharmacy_orders','INSERT') as direct_order_insert,
  has_table_privilege(current_user,'public.pharmacy_quotes','INSERT') as direct_quote_insert,
  has_table_privilege(current_user,'public.pharmacy_quote_items','UPDATE') as direct_quote_item_update,
  has_function_privilege(current_user,'public.patient_request_pharmacy_delivery(uuid,text,text,numeric,numeric)','EXECUTE') as can_call_patient_rpc,
  has_function_privilege(current_user,'public.pharmacy_submit_quote(uuid,jsonb)','EXECUTE') as can_call_pharmacy_rpc;
rollback;
