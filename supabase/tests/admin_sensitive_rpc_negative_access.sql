-- Negative authorization regression for every admin-only operational RPC in the
-- courier, pharmacy dispatch, financial, and doctor-review workflows.
-- Run only after migrations on a disposable local/test database. No fixture rows
-- are inserted and the transaction is rolled back.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000000',true);
select set_config('request.jwt.claim.role','authenticated',true);

do $test$
declare
  r record;
begin
  -- An authenticated user without an active admin profile must be rejected by
  -- each admin-only RPC before its business operation is evaluated.
  for r in
    select * from (values
      ('admin_get_dispatchable_orders','غير مصرح'),
      ('admin_get_available_couriers','غير مصرح'),
      ('admin_dispatch_pharmacy_order','غير مصرح'),
      ('admin_get_failed_delivery_jobs','غير مصرح'),
      ('admin_reassign_failed_delivery','غير مصرح'),
      ('admin_record_courier_debt_payment','غير مصرح'),
      ('admin_get_courier_financials','غير مصرح'),
      ('admin_set_doctor_review_visibility','غير مصرح')
    ) as expected(function_name, expected_message)
  loop
    begin
      case r.function_name
        when 'admin_get_dispatchable_orders' then
          perform * from public.admin_get_dispatchable_orders();
        when 'admin_get_available_couriers' then
          perform * from public.admin_get_available_couriers('العبور');
        when 'admin_dispatch_pharmacy_order' then
          perform * from public.admin_dispatch_pharmacy_order(
            '00000000-0000-0000-0000-000000000001'::uuid,
            '00000000-0000-0000-0000-000000000002'::uuid,
            array[]::uuid[]
          );
        when 'admin_get_failed_delivery_jobs' then
          perform * from public.admin_get_failed_delivery_jobs();
        when 'admin_reassign_failed_delivery' then
          perform * from public.admin_reassign_failed_delivery(
            '00000000-0000-0000-0000-000000000001'::uuid,
            '00000000-0000-0000-0000-000000000002'::uuid
          );
        when 'admin_record_courier_debt_payment' then
          perform * from public.admin_record_courier_debt_payment(
            '00000000-0000-0000-0000-000000000002'::uuid,100,'negative-test'
          );
        when 'admin_get_courier_financials' then
          perform * from public.admin_get_courier_financials();
        when 'admin_set_doctor_review_visibility' then
          perform * from public.admin_set_doctor_review_visibility(
            '00000000-0000-0000-0000-000000000003'::uuid,false
          );
      end case;
      raise exception 'FAIL_UNAUTHORIZED_ADMIN_RPC_ALLOWED: %',r.function_name;
    exception when others then
      if sqlerrm like 'FAIL_UNAUTHORIZED_ADMIN_RPC_ALLOWED:%' then
        raise;
      end if;
      if position(r.expected_message in sqlerrm)=0 then
        raise exception 'Unexpected rejection for %: %',r.function_name,sqlerrm;
      end if;
    end;
  end loop;
end
$test$;

-- These RPCs must be callable by authenticated clients only so their internal
-- active-admin guards can run; anon/public must not bypass the authenticated JWT.
do $acl$
declare
  r record;
begin
  for r in
    select * from (values
      ('public.admin_get_dispatchable_orders()'::regprocedure),
      ('public.admin_get_available_couriers(text)'::regprocedure),
      ('public.admin_dispatch_pharmacy_order(uuid,uuid,uuid[])'::regprocedure),
      ('public.admin_get_failed_delivery_jobs()'::regprocedure),
      ('public.admin_reassign_failed_delivery(uuid,uuid)'::regprocedure),
      ('public.admin_record_courier_debt_payment(uuid,integer,text)'::regprocedure),
      ('public.admin_get_courier_financials()'::regprocedure),
      ('public.admin_set_doctor_review_visibility(uuid,boolean)'::regprocedure)
    ) as expected(signature)
  loop
    if has_function_privilege('anon',r.signature,'EXECUTE')
       or has_function_privilege('public',r.signature,'EXECUTE')
       or not has_function_privilege('authenticated',r.signature,'EXECUTE') then
      raise exception 'Unexpected EXECUTE ACL for admin RPC %.',r.signature;
    end if;
  end loop;
end
$acl$;
rollback;
