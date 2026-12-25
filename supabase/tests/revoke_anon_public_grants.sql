-- Verify anon has no direct table or sequence privileges in the exposed public schema.
begin;

do $test$
declare r record;
begin
  for r in
    select c.oid::regclass as object_name
    from pg_class c
    join pg_namespace n on n.oid=c.relnamespace
    where n.nspname='public'
      and c.relkind in ('r','p','v','m','f')
  loop
    if has_table_privilege('anon',r.object_name,'SELECT')
       or has_table_privilege('anon',r.object_name,'INSERT')
       or has_table_privilege('anon',r.object_name,'UPDATE')
       or has_table_privilege('anon',r.object_name,'DELETE')
       or has_table_privilege('anon',r.object_name,'TRUNCATE')
       or has_table_privilege('anon',r.object_name,'REFERENCES')
       or has_table_privilege('anon',r.object_name,'TRIGGER') then
      raise exception 'anon retains a table privilege on %',r.object_name;
    end if;
  end loop;

  for r in
    select c.oid::regclass as object_name
    from pg_class c
    join pg_namespace n on n.oid=c.relnamespace
    where n.nspname='public' and c.relkind='S'
  loop
    if has_sequence_privilege('anon',r.object_name,'USAGE')
       or has_sequence_privilege('anon',r.object_name,'SELECT')
       or has_sequence_privilege('anon',r.object_name,'UPDATE') then
      raise exception 'anon retains a sequence privilege on %',r.object_name;
    end if;
  end loop;

  if exists(
    select 1 from pg_policies
    where schemaname='public' and ('anon'=any(roles) or 'public'=any(roles))
  ) then
    raise exception 'Review public/anon RLS policies before removing anon grants.';
  end if;
end
$test$;

rollback;
