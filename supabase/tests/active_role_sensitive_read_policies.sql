-- Confirm sensitive operational read policies bind access to active accounts and correct roles.
begin;

do $test$
declare
  r record;
  v_qual text;
  v_expected text[] := array[
    'prescriptions_read_parties',
    'prescription_items_read_parties',
    'pharmacy_orders_read_patient',
    'pharmacy_quotes_read_order_patient_or_pharmacy',
    'pharmacy_quote_items_read_related',
    'delivery_jobs_read_parties',
    'delivery_stops_read_related'
  ];
begin
  for r in
    select tablename,policyname,qual
    from pg_policies
    where schemaname='public' and policyname=any(v_expected)
  loop
    if r.qual is null or r.qual not ilike '%active_profile_id_for_role%' then
      raise exception 'Policy % on % is missing an active-account check.',r.policyname,r.tablename;
    end if;

    if r.policyname in ('prescriptions_read_parties','prescription_items_read_parties')
       and (r.qual not ilike '%active_profile_id_for_role%' or r.qual not ilike '%patient%' or r.qual not ilike '%doctor%') then
      raise exception 'Prescription policies must use active patient and doctor profile resolution.';
    elsif r.policyname='pharmacy_orders_read_patient'
       and (r.qual not ilike '%active_profile_id_for_role%' or r.qual not ilike '%patient%') then
      raise exception 'Patient order policy must enforce the patient role.';
    elsif r.policyname in ('pharmacy_quotes_read_order_patient_or_pharmacy','pharmacy_quote_items_read_related')
       and (r.qual not ilike '%active_profile_id_for_role%' or r.qual not ilike '%patient%' or r.qual not ilike '%pharmacy%'
            or r.qual not ilike '%is_verified%') then
      raise exception 'Pharmacy quote policies must enforce patient and active verified pharmacy roles.';
    elsif r.policyname in ('delivery_jobs_read_parties','delivery_stops_read_related')
       and (r.qual not ilike '%active_profile_id_for_role%' or r.qual not ilike '%patient%' or r.qual not ilike '%courier%') then
      raise exception 'Delivery read policies must enforce patient and courier roles.';
    end if;
  end loop;

  if (select count(*) from pg_policies where schemaname='public' and policyname=any(v_expected))<>7 then
    raise exception 'One or more operational read policies are missing.';
  end if;

  select qual into v_qual from pg_policies
  where schemaname='public' and tablename='courier_ledger' and policyname='courier_ledger_read_owner';
  if v_qual is null or v_qual not ilike '%role%' or v_qual not ilike '%courier%' then
    raise exception 'Courier ledger owner policy must enforce courier role.';
  end if;

  select qual into v_qual from pg_policies
  where schemaname='public' and tablename='courier_debt_payments' and policyname='courier_debt_payments_read_owner';
  if v_qual is null or v_qual not ilike '%role%' or v_qual not ilike '%courier%' then
    raise exception 'Courier debt owner policy must enforce courier role.';
  end if;
end
$test$;

rollback;
