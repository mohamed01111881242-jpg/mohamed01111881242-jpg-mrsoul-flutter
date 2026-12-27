-- Provider receivable accounting and role-boundary regression checks.
begin;

do $test$
begin
  if not exists (
    select 1 from information_schema.columns
    where table_schema='public' and table_name='commission_ledger'
      and column_name='partner_profile_id'
  ) then raise exception 'commission ledger partner attribution column is missing'; end if;

  if not exists (
    select 1 from pg_policies
    where schemaname='public' and tablename='commission_ledger'
      and policyname='commission_ledger_partner_read_own'
  ) then raise exception 'provider own-ledger policy is missing'; end if;

  if to_regclass('public.partner_commission_receipts') is null then
    raise exception 'provider settlement receipt table is missing';
  end if;

  if to_regprocedure('public.partner_get_my_commission_account()') is null
     or to_regprocedure('public.admin_get_partner_commissions()') is null
     or to_regprocedure('public.admin_approve_partner_commission(uuid,text)') is null
     or to_regprocedure('public.admin_record_partner_commission_receipt(uuid,text)') is null then
    raise exception 'one or more provider receivable RPCs are missing';
  end if;

  if not exists (
    select 1 from pg_constraint
    where conrelid='public.commission_settings'::regclass
      and conname='commission_settings_collection_enabled_check'
  ) then
    -- The original migration uses an inline check; locate the invariant by definition instead.
    if not exists (
      select 1 from pg_constraint c
      where c.conrelid='public.commission_settings'::regclass
        and pg_get_constraintdef(c.oid) like '%collection_enabled = false%'
    ) then raise exception 'direct provider collection invariant is missing'; end if;
  end if;
end
$test$;

set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000000',true);

do $test$
begin
  begin
    perform * from public.partner_get_my_commission_account();
    raise exception 'FAIL_UNAUTHENTICATED_PARTNER_ACCOUNT';
  exception when others then
    if sqlerrm='FAIL_UNAUTHENTICATED_PARTNER_ACCOUNT' then raise; end if;
    if sqlerrm not like '%مقدم خدمة نشط%' then raise exception 'Unexpected partner account rejection: %',sqlerrm; end if;
  end;

  begin
    perform * from public.admin_get_partner_commissions();
    raise exception 'FAIL_NONADMIN_PARTNER_LEDGER';
  exception when others then
    if sqlerrm='FAIL_NONADMIN_PARTNER_LEDGER' then raise; end if;
    if sqlerrm not like '%غير مصرح%' then raise exception 'Unexpected admin queue rejection: %',sqlerrm; end if;
  end;

  begin
    perform * from public.admin_approve_partner_commission('00000000-0000-0000-0000-000000000000'::uuid,null);
    raise exception 'FAIL_NONADMIN_APPROVE';
  exception when others then
    if sqlerrm='FAIL_NONADMIN_APPROVE' then raise; end if;
    if sqlerrm not like '%غير مصرح%' then raise exception 'Unexpected approval rejection: %',sqlerrm; end if;
  end;

  begin
    perform * from public.admin_record_partner_commission_receipt('00000000-0000-0000-0000-000000000000'::uuid,null);
    raise exception 'FAIL_NONADMIN_RECEIPT';
  exception when others then
    if sqlerrm='FAIL_NONADMIN_RECEIPT' then raise; end if;
    if sqlerrm not like '%غير مصرح%' then raise exception 'Unexpected receipt rejection: %',sqlerrm; end if;
  end;
end
$test$;

rollback;
