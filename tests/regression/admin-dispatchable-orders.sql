-- Run after migration 20261225191000_fix_admin_dispatchable_order_sort.sql
-- in a disposable Supabase database or a controlled post-deploy smoke window.
-- Uses the existing admin identity only for a read-only aggregate; no patient
-- address, coordinates, or order contents are returned by this test.

begin;
select set_config(
  'request.jwt.claim.sub',
  (select user_id::text
   from public.profiles
   where role = 'admin'::public.account_role and is_active = true
   limit 1),
  true
);
set local role authenticated;

do $test$
declare
  v_count bigint;
  v_definition text;
begin
  select pg_get_functiondef('public.admin_get_dispatchable_orders()'::regprocedure)
    into v_definition;

  if position('q.created_at' in v_definition) > 0 then
    raise exception 'Regression: dispatch queue still references missing pharmacy_quotes.created_at';
  end if;
  if position('q.submitted_at' in v_definition) = 0 then
    raise exception 'Regression: dispatch queue must order accepted quotes by submitted_at';
  end if;

  select pg_get_functiondef('public.pharmacy_get_my_accepted_orders()'::regprocedure)
    into v_definition;
  if position('q.created_at' in v_definition) > 0 then
    raise exception 'Regression: pharmacy accepted-orders function still references missing pharmacy_quotes.created_at';
  end if;
  if position('q.submitted_at' in v_definition) = 0 then
    raise exception 'Regression: pharmacy accepted-orders function must order quotes by submitted_at';
  end if;

  select count(*) into v_count
  from public.admin_get_dispatchable_orders();

  raise notice 'PASS: dispatch queue function executed; % eligible synthetic/test orders visible', v_count;
end
$test$;

rollback;
