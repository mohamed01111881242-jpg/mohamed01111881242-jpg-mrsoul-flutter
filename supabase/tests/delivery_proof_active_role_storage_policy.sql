-- Delivery proof storage access must use active patient/courier identities, never raw profile subqueries.
do $test$
declare
  v_qual text;
begin
  select qual into v_qual
  from pg_policies
  where schemaname='storage'
    and tablename='objects'
    and policyname='delivery_proof_read_related'
    and cmd='SELECT';

  if v_qual is null then
    raise exception 'Delivery proof read policy is missing.';
  end if;

  if v_qual not ilike '%active_profile_id_for_role%'
     or v_qual not ilike '%patient%'
     or v_qual not ilike '%courier%'
     or v_qual not ilike '%is_active_admin%'
     or v_qual not ilike '%mawedak-private-files%' then
    raise exception 'Delivery proof reads must be limited to active patients, active couriers, and active admins.';
  end if;

  if v_qual ilike '%public.profiles%' then
    raise exception 'Delivery proof policy must not query profiles directly.';
  end if;
end
$test$;
