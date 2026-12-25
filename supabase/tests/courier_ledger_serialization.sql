-- Static regression checks for courier ledger serialization and debt reservations.
-- Run after the migration in a disposable project or inside a rollback-only transaction.
begin;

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

  v_profile_lock:=position('from public.profiles p' in lower(v_payment));
  v_row_lock:=position('for update' in lower(v_payment));
  v_ledger_read:=position('from public.courier_ledger l' in lower(v_payment));
  if v_profile_lock=0 or v_row_lock<=v_profile_lock or v_ledger_read<=v_row_lock then
    raise exception 'Debt collection must lock the courier profile before reading the ledger.';
  end if;

  v_profile_lock:=position('from public.profiles p' in lower(v_start));
  v_row_lock:=position('for update' in lower(v_start));
  v_job_read:=position('from public.delivery_jobs j' in lower(v_start));
  if v_profile_lock=0 or v_row_lock<=v_profile_lock or v_job_read<=v_row_lock
     or position('v_reserved' in lower(v_start))=0
     or position('sum(j.platform_share_piasters)' in lower(v_start))=0
     or position('in_progress' in lower(v_start))=0 then
    raise exception 'Delivery start must lock the courier first and reserve in-progress platform fees.';
  end if;

  v_profile_lock:=position('from public.profiles p' in lower(v_complete));
  v_row_lock:=position('for update' in lower(v_complete));
  v_job_read:=position('from public.delivery_jobs j' in lower(v_complete));
  if v_profile_lock=0 or v_row_lock<=v_profile_lock or v_job_read<=v_row_lock then
    raise exception 'Delivery completion must lock the courier profile before the delivery job.';
  end if;

  if has_function_privilege('anon','public.courier_start_delivery_server(uuid,uuid,numeric,numeric,numeric)','EXECUTE') then
    raise exception 'anon must not execute the server-only route RPC.';
  end if;
  if has_function_privilege('authenticated','public.courier_start_delivery_server(uuid,uuid,numeric,numeric,numeric)','EXECUTE') then
    raise exception 'authenticated must not execute the server-only route RPC.';
  end if;
end
$test$;

rollback;
