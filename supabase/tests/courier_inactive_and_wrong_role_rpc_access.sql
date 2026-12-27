-- Synthetic-only negative authorization test. Depends on the committed fixture
-- created by courier-start-concurrency.sh immediately before this test.
-- Run only on the isolated CI database; transaction rollback restores is_active.
begin;

do $fixture$
declare n integer;
begin
  update public.profiles
     set is_active=false
   where id='a2000000-0000-4000-8000-000000000003'::uuid
     and role='courier'::public.account_role;
  get diagnostics n = row_count;
  if n <> 1 then
    raise exception 'Expected exactly one synthetic courier fixture; found %.',n;
  end if;
end
$fixture$;

set local role authenticated;
select set_config('request.jwt.claim.role','authenticated',true);

-- An active patient must not call courier-only RPCs.
select set_config('request.jwt.claim.sub','a1000000-0000-4000-8000-000000000001',true);
do $patient$
begin
  begin
    perform * from public.courier_get_my_delivery_jobs();
    raise exception 'FAIL_PATIENT_CALLED_COURIER_RPC';
  exception when others then
    if sqlerrm = 'FAIL_PATIENT_CALLED_COURIER_RPC' then raise; end if;
    if position('يجب تسجيل الدخول بحساب مندوب منصة نشط.' in sqlerrm)=0 then
      raise exception 'Unexpected patient rejection: %',sqlerrm;
    end if;
  end;
end
$patient$;

-- A courier whose profile is inactive must also be rejected.
select set_config('request.jwt.claim.sub','a1000000-0000-4000-8000-000000000003',true);
do $inactive$
begin
  begin
    perform * from public.courier_get_my_delivery_jobs();
    raise exception 'FAIL_INACTIVE_COURIER_CALLED_RPC';
  exception when others then
    if sqlerrm = 'FAIL_INACTIVE_COURIER_CALLED_RPC' then raise; end if;
    if position('يجب تسجيل الدخول بحساب مندوب منصة نشط.' in sqlerrm)=0 then
      raise exception 'Unexpected inactive-courier rejection: %',sqlerrm;
    end if;
  end;
end
$inactive$;

rollback;
