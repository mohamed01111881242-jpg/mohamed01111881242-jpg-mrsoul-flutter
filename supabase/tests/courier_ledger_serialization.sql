-- Static regression checks for the courier ledger serialization migration.
-- Run after migrations in a disposable project or inside a rollback-only transaction.
begin;

do $test$
declare
  v_payment text;
  v_start text;
  v_complete text;
begin
  select pg_get_functiondef('public.admin_record_courier_debt_payment(uuid,integer,text)'::regprocedure)
    into v_payment;
  select pg_get_functiondef('public.courier_start_delivery_server(uuid,uuid,numeric,numeric,numeric)'::regprocedure)
    into v_start;
  select pg_get_functiondef('public.courier_complete_delivery(uuid,numeric,boolean,text,text,text)'::regprocedure)
    into v_complete;

  if position('for update' in lower(v_payment))=0 then
    raise exception 'Debt collection must lock the courier profile row.';
  end if;
  if position('for update' in lower(v_start))=0
     or position('v_reserved' in lower(v_start))=0
     or position('in_progress' in lower(v_start))=0 then
    raise exception 'Delivery start must lock the courier and reserve in-progress platform fees.';
  end if;
  if position('for update' in lower(v_complete))=0 then
    raise exception 'Delivery completion must lock the courier profile row.';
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
