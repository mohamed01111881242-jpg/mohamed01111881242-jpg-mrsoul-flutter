-- Sensitive read policies must require active accounts and the correct role.
begin;

do $test$
declare
  r record;
  v_expected text[] := case
    when to_regclass('public.delivery_job_events') is not null then array[
      'prescriptions_read_parties',
      'prescription_items_read_parties',
      'delivery_events_read_parties'
    ]
    else array['prescriptions_read_parties','prescription_items_read_parties']
  end;
begin
  for r in
    select tablename,policyname,qual
    from pg_policies
    where schemaname='public' and policyname=any(v_expected)
  loop
    if r.qual is null or r.qual not ilike '%is_active%' then
      raise exception 'Policy % on % is missing active-account enforcement.',r.policyname,r.tablename;
    end if;
    if r.policyname='prescriptions_read_parties'
       and (r.qual not ilike '%patient%' or r.qual not ilike '%doctor%' or r.qual not ilike '%role%') then
      raise exception 'Prescription reads must be restricted to active patient and doctor profiles.';
    elsif r.policyname='prescription_items_read_parties'
       and (r.qual not ilike '%patient%' or r.qual not ilike '%doctor%' or r.qual not ilike '%role%') then
      raise exception 'Prescription item reads must be restricted to active patient and doctor profiles.';
    elsif r.policyname='delivery_events_read_parties'
       and (r.qual not ilike '%patient%' or r.qual not ilike '%courier%' or r.qual not ilike '%role%') then
      raise exception 'Delivery event reads must be restricted to active patient and courier profiles.';
    end if;
  end loop;

  if (select count(*) from pg_policies where schemaname='public' and policyname=any(v_expected))<>cardinality(v_expected) then
    raise exception 'One or more sensitive read policies are missing.';
  end if;
end
$test$;

rollback;
