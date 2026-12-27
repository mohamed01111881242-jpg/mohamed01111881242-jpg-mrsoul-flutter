-- Static regression test for the courier debt collection serialization guard.
-- Run against an isolated database after applying migrations. This does not
-- replace the required two-session concurrency integration test.
do $$
declare
  v_definition text;
  v_lock_position integer;
  v_sum_position integer;
begin
  select pg_get_functiondef(
    'public.admin_record_courier_debt_payment(uuid,integer,text)'::regprocedure
  ) into v_definition;

  if v_definition is null then
    raise exception 'Debt collection RPC is missing.';
  end if;

  if position('private.is_active_admin()' in v_definition) = 0 then
    raise exception 'Debt collection RPC is missing its active-admin authorization guard.';
  end if;

  v_lock_position := position('for update' in lower(v_definition));
  v_sum_position := position('sum(l.amount_piasters)' in lower(v_definition));

  if v_lock_position = 0 or v_sum_position = 0 or v_lock_position > v_sum_position then
    raise exception 'Courier profile row must be locked before calculating the debt balance.';
  end if;

  if position('set search_path to ''''' in lower(v_definition)) = 0 then
    raise exception 'Debt collection RPC must pin an empty search_path.';
  end if;
end;
$$;
