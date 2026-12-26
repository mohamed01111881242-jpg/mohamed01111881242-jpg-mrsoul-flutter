-- Static regression test for private delivery-proof storage access.
do $$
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

  if position('is_active = true' in lower(v_qual)) = 0 then
    raise exception 'Delivery proof read policy must require active profiles.';
  end if;

  if position('role = ''patient''' in lower(v_qual)) = 0
     or position('role = ''courier''' in lower(v_qual)) = 0 then
    raise exception 'Delivery proof access must validate patient and courier roles.';
  end if;

  if position('private.is_active_admin()' in lower(v_qual)) = 0 then
    raise exception 'Delivery proof read policy must preserve active admin access.';
  end if;
end;
$$;
