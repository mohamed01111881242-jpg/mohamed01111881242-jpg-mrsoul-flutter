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
  if not exists (
    select 1
    from pg_proc p
    join pg_namespace n on n.oid=p.pronamespace
    join pg_roles owner_role on owner_role.oid=p.proowner
    where n.nspname='private'
      and p.proname='active_profile_id_for_role'
      and owner_role.rolname='postgres'
      and coalesce(array_to_string(p.proconfig,','),'') ilike '%row_security=off%'
  ) then
    raise exception 'Active profile resolver must be postgres-owned with row_security=off.';
  end if;

  -- Admin read policies must call the non-recursive SECURITY DEFINER helper.
  for r in
    select tablename,policyname,qual
    from pg_policies
    where schemaname='public'
      and policyname in (
        'profiles_admin_read_all',
        'clinics_admin_read_all',
        'appointments_admin_read_all',
        'pharmacies_admin_read_all',
        'delivery_jobs_admin_read_all',
        'pharmacy_orders_admin_read_all',
        'pharmacy_quotes_admin_read_all'
      )
  loop
    if r.qual is null
       or r.qual not ilike '%is_active_admin%'
       or r.qual ilike '%public.profiles%' then
      raise exception 'Admin policy % on % must use the non-recursive active-admin helper.',r.policyname,r.tablename;
    end if;
  end loop;

  if (select count(*) from pg_policies
      where schemaname='public'
        and policyname in (
          'profiles_admin_read_all',
          'clinics_admin_read_all',
          'appointments_admin_read_all',
          'pharmacies_admin_read_all',
          'delivery_jobs_admin_read_all',
          'pharmacy_orders_admin_read_all',
          'pharmacy_quotes_admin_read_all'
        ))<>7 then
    raise exception 'One or more admin read policies are missing.';
  end if;

  if not exists (
    select 1
    from pg_proc p
    join pg_namespace n on n.oid=p.pronamespace
    join pg_roles owner_role on owner_role.oid=p.proowner
    where n.nspname='private'
      and p.proname='is_active_admin'
      and owner_role.rolname='postgres'
      and coalesce(array_to_string(p.proconfig,','),'') ilike '%row_security=off%'
  ) then
    raise exception 'Active admin helper must be postgres-owned with row_security=off.';
  end if;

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
