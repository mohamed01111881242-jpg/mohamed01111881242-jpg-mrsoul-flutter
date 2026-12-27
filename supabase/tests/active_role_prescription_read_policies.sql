-- Ensure prescription and prescription-item reads require an active account
-- with the matching patient/doctor role.
begin;

do $test$
declare
  v_qual text;
  v_rls boolean;
begin
  select c.relrowsecurity into v_rls
  from pg_class c
  join pg_namespace n on n.oid=c.relnamespace
  where n.nspname='public' and c.relname='prescriptions';
  if coalesce(v_rls,false)=false then
    raise exception 'RLS must remain enabled on prescriptions.';
  end if;

  select qual into v_qual
  from pg_policies
  where schemaname='public' and tablename='prescriptions'
    and policyname='prescriptions_read_parties';
  if v_qual is null
     or v_qual not ilike '%auth.uid%'
     or v_qual not ilike '%is_active%'
     or v_qual not ilike '%patient%'
     or v_qual not ilike '%doctor%'
     or v_qual not ilike '%role%' then
    raise exception 'Prescription reads must be limited to active patient/doctor owners.';
  end if;

  select c.relrowsecurity into v_rls
  from pg_class c
  join pg_namespace n on n.oid=c.relnamespace
  where n.nspname='public' and c.relname='prescription_items';
  if coalesce(v_rls,false)=false then
    raise exception 'RLS must remain enabled on prescription_items.';
  end if;

  select qual into v_qual
  from pg_policies
  where schemaname='public' and tablename='prescription_items'
    and policyname='prescription_items_read_parties';
  if v_qual is null
     or v_qual not ilike '%auth.uid%'
     or v_qual not ilike '%is_active%'
     or v_qual not ilike '%patient%'
     or v_qual not ilike '%doctor%'
     or v_qual not ilike '%role%' then
    raise exception 'Prescription item reads must inherit active patient/doctor access only.';
  end if;
end
$test$;

rollback;
