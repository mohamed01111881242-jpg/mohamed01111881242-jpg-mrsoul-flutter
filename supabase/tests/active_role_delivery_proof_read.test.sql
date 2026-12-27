-- Delivery proof access must be restricted to active, correctly-typed parties.
do $$
declare
  v_qual text;
  v_rls boolean;
begin
  select c.relrowsecurity into v_rls
  from pg_class c
  join pg_namespace n on n.oid = c.relnamespace
  where n.nspname = 'storage' and c.relname = 'objects';
  if coalesce(v_rls, false) = false then
    raise exception 'RLS must remain enabled on storage.objects.';
  end if;

  select qual into v_qual
  from pg_policies
  where schemaname = 'storage'
    and tablename = 'objects'
    and policyname = 'delivery_proof_read_related';

  if v_qual is null
     or v_qual not ilike '%auth.uid%'
     or v_qual not ilike '%is_active%'
     or v_qual not ilike '%patient%'
     or v_qual not ilike '%courier%'
     or v_qual not ilike '%is_active_admin%'
     or v_qual not ilike '%mawedak-private-files%' then
    raise exception 'Delivery proof reads must require an active admin, active patient, or active courier on the related job.';
  end if;
end;
$$;
