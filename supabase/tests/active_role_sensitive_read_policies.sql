-- Confirm sensitive operational read policies bind access to active accounts and correct roles.
begin;

do $test$
declare r record;
begin
  for r in
    select tablename,policyname,qual
    from pg_policies
    where schemaname='public'
      and policyname in (
        'pharmacy_orders_read_patient',
        'pharmacy_quotes_read_order_patient_or_pharmacy',
        'pharmacy_quote_items_read_related',
        'delivery_jobs_read_parties',
        'delivery_stops_read_related'
      )
  loop
    if r.qual is null or r.qual not ilike '%is_active%' then
      raise exception 'Policy % on % is missing an active-account check.',r.policyname,r.tablename;
    end if;
  end loop;

  if (select count(*) from pg_policies where schemaname='public'
      and policyname in (
        'pharmacy_orders_read_patient',
        'pharmacy_quotes_read_order_patient_or_pharmacy',
        'pharmacy_quote_items_read_related',
        'delivery_jobs_read_parties',
        'delivery_stops_read_related'
      ))<>5 then
    raise exception 'One or more operational read policies are missing.';
  end if;

  if (select qual from pg_policies where schemaname='public'
      and tablename='courier_ledger' and policyname='courier_ledger_read_owner') not ilike '%role%' then
    raise exception 'Courier ledger owner policy must enforce courier role.';
  end if;
  if (select qual from pg_policies where schemaname='public'
      and tablename='courier_debt_payments' and policyname='courier_debt_payments_read_owner') not ilike '%role%' then
    raise exception 'Courier debt owner policy must enforce courier role.';
  end if;
end
$test$;

rollback;
