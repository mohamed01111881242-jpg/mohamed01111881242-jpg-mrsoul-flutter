-- Case-difficulty and review authorization regression tests.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000000',true);
do $test$ begin
  begin
    perform * from public.get_patient_appointment_history();
    raise exception 'FAIL_PATIENT_HISTORY';
  exception when others then
    if sqlerrm='FAIL_PATIENT_HISTORY' then raise; end if;
    if sqlerrm not like '%حساب مريض نشط%' then raise exception 'Unexpected history rejection: %',sqlerrm; end if;
  end;
end $test$;
do $test$ begin
  begin
    perform * from public.patient_submit_doctor_review('00000000-0000-0000-0000-000000000000'::uuid,5,null);
    raise exception 'FAIL_REVIEW';
  exception when others then
    if sqlerrm='FAIL_REVIEW' then raise; end if;
    if sqlerrm not like '%حساب مريض نشط%' then raise exception 'Unexpected review rejection: %',sqlerrm; end if;
  end;
end $test$;
select current_user test_role,
 has_table_privilege(current_user,'public.doctor_reviews','INSERT') direct_review_insert,
 has_table_privilege(current_user,'public.doctor_reviews','UPDATE') direct_review_update,
 has_function_privilege(current_user,'public.create_patient_appointment_with_difficulty(uuid,timestamp with time zone,jsonb,boolean,boolean,numeric,numeric,text)','EXECUTE') difficulty_rpc,
 has_function_privilege(current_user,'public.patient_submit_doctor_review(uuid,integer,text)','EXECUTE') review_rpc;
rollback;
