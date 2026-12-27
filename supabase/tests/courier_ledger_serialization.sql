-- The restored delivery-job schema must match the hosted billing invariants.
do $schema$
begin
  if not exists (
    select 1 from information_schema.columns
    where table_schema='public' and table_name='profiles'
      and column_name='courier_kind' and data_type='text'
      and is_nullable='NO' and column_default like '%platform%'
  ) then
    raise exception 'profiles.courier_kind must exist for role-specific courier dispatch.';
  end if;

  if not exists (
    select 1 from pg_constraint
    where conrelid='public.profiles'::regclass
      and conname='profiles_courier_kind_check'
      and position('platform' in lower(pg_get_constraintdef(oid))) > 0
      and position('pharmacy' in lower(pg_get_constraintdef(oid))) > 0
      and position('role' in lower(pg_get_constraintdef(oid))) > 0
      and position('courier' in lower(pg_get_constraintdef(oid))) > 0
  ) then
    raise exception 'Courier kind must be NOT NULL and constrained by both role and platform/pharmacy value.';
  end if;

  if to_regclass('public.pharmacy_couriers') is null then
    raise exception 'Pharmacy courier assignments relation is missing.';
  end if;

  if not exists (
    select 1 from pg_class
    where oid='public.pharmacy_couriers'::regclass and relrowsecurity
  ) then
    raise exception 'Pharmacy courier assignments must have row-level security enabled.';
  end if;

  if not exists (
    select 1 from information_schema.columns
    where table_schema='public' and table_name='delivery_jobs'
      and column_name='billing_distance_source'
      and is_nullable='NO' and column_default like '%map%'
  ) then
    raise exception 'billing_distance_source must be NOT NULL with the map default.';
  end if;

  if not exists (
    select 1 from information_schema.columns
    where table_schema='public' and table_name='delivery_jobs'
      and column_name='settings_snapshot'
      and is_nullable='NO' and column_default like '%{}%'
  ) then
    raise exception 'settings_snapshot must be NOT NULL with an empty-object default for legacy rows.';
  end if;

  if not exists (
    select 1 from pg_constraint
    where conrelid='public.delivery_jobs'::regclass
      and conname='delivery_jobs_billing_distance_source_check'
  ) then
    raise exception 'The map-only billing distance source constraint is missing.';
  end if;
end
$schema$;

-- Static regression checks for courier ledger serialization, identity guards, and RPC ACLs.
-- Run after the migration in a disposable project. This is not a concurrency test.
do $test$
declare
  v_payment text;
  v_start text;
  v_complete text;
  v_profile_lock integer;
  v_row_lock integer;
  v_ledger_read integer;
  v_job_read integer;
begin
  select pg_get_functiondef('public.admin_record_courier_debt_payment(uuid,integer,text)'::regprocedure)
    into v_payment;
  select pg_get_functiondef('public.courier_start_delivery_server(uuid,uuid,numeric,numeric,numeric)'::regprocedure)
    into v_start;
  select pg_get_functiondef('public.courier_complete_delivery(uuid,numeric,boolean,text,text,text)'::regprocedure)
    into v_complete;

  -- Admin collection must authorize an active administrator and lock before reading the ledger.
  if position('private.is_active_admin()' in lower(v_payment))=0 then
    raise exception 'Debt collection must verify an active administrator.';
  end if;
  v_profile_lock:=position('from public.profiles p' in lower(v_payment));
  v_row_lock:=position('for update' in lower(v_payment));
  v_ledger_read:=position('from public.courier_ledger l' in lower(v_payment));
  if v_profile_lock=0 or v_row_lock<=v_profile_lock or v_ledger_read<=v_row_lock then
    raise exception 'Debt collection must lock the courier profile before reading the ledger.';
  end if;

  -- Start is server-only, locks courier then job, and reserves all in-flight platform fees.
  v_profile_lock:=position('from public.profiles p' in lower(v_start));
  v_row_lock:=position('for update' in lower(v_start));
  v_job_read:=position('from public.delivery_jobs j' in lower(v_start));
  if v_profile_lock=0 or v_row_lock<=v_profile_lock or v_job_read<=v_row_lock
     or position('v_reserved' in lower(v_start))=0
     or position('sum(j.platform_share_piasters)' in lower(v_start))=0
     or position('in_progress' in lower(v_start))=0 then
    raise exception 'Delivery start must lock the courier first and reserve in-progress platform fees.';
  end if;

  -- Completion must derive the courier from auth.uid(), then lock courier before job.
  if position('auth.uid()' in lower(v_complete))=0
     or position('p.user_id=' in lower(v_complete))=0 then
    raise exception 'Completion must derive courier identity from the authenticated user.';
  end if;
  v_profile_lock:=position('from public.profiles p' in lower(v_complete));
  v_row_lock:=position('for update' in lower(v_complete));
  v_job_read:=position('from public.delivery_jobs j' in lower(v_complete));
  if v_profile_lock=0 or v_row_lock<=v_profile_lock or v_job_read<=v_row_lock then
    raise exception 'Delivery completion must lock the courier profile before the delivery job.';
  end if;

  -- Effective execute privileges expected by the app's call paths.
  if has_function_privilege('anon','public.courier_start_delivery_server(uuid,uuid,numeric,numeric,numeric)','EXECUTE')
     or has_function_privilege('authenticated','public.courier_start_delivery_server(uuid,uuid,numeric,numeric,numeric)','EXECUTE') then
    raise exception 'The server-only route RPC must not be executable by anon or authenticated.';
  end if;
  if not has_function_privilege('service_role','public.courier_start_delivery_server(uuid,uuid,numeric,numeric,numeric)','EXECUTE') then
    raise exception 'service_role must execute the server-only route RPC.';
  end if;

  if has_function_privilege('anon','public.courier_complete_delivery(uuid,numeric,boolean,text,text,text)','EXECUTE')
     or not has_function_privilege('authenticated','public.courier_complete_delivery(uuid,numeric,boolean,text,text,text)','EXECUTE') then
    raise exception 'Completion RPC must be authenticated-only.';
  end if;
  if has_function_privilege('anon','public.admin_record_courier_debt_payment(uuid,integer,text)','EXECUTE')
     or not has_function_privilege('authenticated','public.admin_record_courier_debt_payment(uuid,integer,text)','EXECUTE') then
    raise exception 'Debt collection RPC must be authenticated-only; active-admin authorization remains inside the function.';
  end if;
end
$test$;
