-- Static regression test: the courier profile lock must precede the shared debt sum.
do $$
declare
  v_definition text;
  v_lock_position integer;
  v_sum_position integer;
begin
  select pg_get_functiondef(
    'public.courier_start_delivery(uuid,numeric,numeric,numeric)'::regprocedure
  ) into v_definition;

  if v_definition is null then
    raise exception 'Courier start RPC is missing.';
  end if;

  if position('for update' in lower(v_definition)) = 0
     or position('sum(l.amount_piasters)' in lower(v_definition)) = 0 then
    raise exception 'Courier start must lock the profile and calculate the shared debt.';
  end if;

  v_lock_position := position('for update' in lower(v_definition));
  v_sum_position := position('sum(l.amount_piasters)' in lower(v_definition));

  if v_lock_position > v_sum_position then
    raise exception 'Courier profile row must be locked before checking the debt limit.';
  end if;

  if position('set search_path to ''''' in lower(v_definition)) = 0 then
    raise exception 'Courier start RPC must pin an empty search_path.';
  end if;
end;
$$;
