-- Regression test: API roles must never have TRUNCATE on public tables.
do $$
declare
  v_tables text;
begin
  select string_agg(format('%I', c.relname), ', ' order by c.relname)
    into v_tables
  from pg_class c
  join pg_namespace n on n.oid = c.relnamespace
  where n.nspname = 'public'
    and c.relkind in ('r', 'p')
    and (
      has_table_privilege('anon', c.oid, 'TRUNCATE')
      or has_table_privilege('authenticated', c.oid, 'TRUNCATE')
    );

  if v_tables is not null then
    raise exception 'API roles retain TRUNCATE on public tables: %', v_tables;
  end if;
end;
$$;

-- Prevent the same privilege from silently returning on future tables.
do $$
begin
  if exists (
    select 1
    from pg_default_acl d
    join pg_namespace n on n.oid = d.defaclnamespace
    cross join lateral aclexplode(d.defaclacl) a
    join pg_roles owner_role on owner_role.oid = d.defaclrole
    where n.nspname = 'public'
      and d.defaclobjtype = 'r'
      and owner_role.rolname in ('postgres', 'supabase_admin')
      and a.grantee in (
        (select oid from pg_roles where rolname = 'anon'),
        (select oid from pg_roles where rolname = 'authenticated')
      )
      and a.privilege_type = 'TRUNCATE'
  ) then
    raise exception 'A public-table default privilege still grants TRUNCATE to an API role.';
  end if;
end;
$$;
