-- Contract checks for exposed SECURITY DEFINER RPCs.
-- This runs only against the disposable local Supabase database in CI.
begin;

do $test$
declare
  v_missing_search_path text;
  v_publicly_executable text;
  v_missing_identity_guard text;
  v_checked integer;
  v_audited_rpc_names text;
begin
  select count(*) into v_checked
  from pg_proc p
  join pg_namespace n on n.oid=p.pronamespace
  where n.nspname='public'
    and p.prosecdef
    and has_function_privilege('authenticated',p.oid,'EXECUTE');

  if v_checked=0 then
    raise exception 'Expected exposed SECURITY DEFINER RPCs to audit.';
  end if;

  select string_agg(p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')', E'\\n' order by p.proname, pg_get_function_identity_arguments(p.oid))
    into v_audited_rpc_names
  from pg_proc p
  join pg_namespace n on n.oid=p.pronamespace
  where n.nspname='public'
    and p.prosecdef
    and has_function_privilege('authenticated',p.oid,'EXECUTE');

  select string_agg(p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')', ', ')
    into v_missing_search_path
  from pg_proc p
  join pg_namespace n on n.oid=p.pronamespace
  where n.nspname='public'
    and p.prosecdef
    and has_function_privilege('authenticated',p.oid,'EXECUTE')
    and not coalesce(p.proconfig,'{}'::text[]) @> array['search_path=""'];

  if v_missing_search_path is not null then
    raise exception 'SECURITY DEFINER RPCs missing an empty search_path: %',v_missing_search_path;
  end if;

  select string_agg(p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')', ', ')
    into v_publicly_executable
  from pg_proc p
  join pg_namespace n on n.oid=p.pronamespace
  where n.nspname='public'
    and p.prosecdef
    and has_function_privilege('anon',p.oid,'EXECUTE');

  if v_publicly_executable is not null then
    raise exception 'SECURITY DEFINER RPCs remain executable by anon/PUBLIC: %',v_publicly_executable;
  end if;

  select string_agg(p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')', ', ')
    into v_missing_identity_guard
  from pg_proc p
  join pg_namespace n on n.oid=p.pronamespace
  where n.nspname='public'
    and p.prosecdef
    and has_function_privilege('authenticated',p.oid,'EXECUTE')
    and p.prosrc !~* '(auth[.]uid[[:space:]]*[(]|private[.]is_active_admin[[:space:]]*[(])';

  if v_missing_identity_guard is not null then
    raise exception 'SECURITY DEFINER RPCs lack a visible caller identity/admin guard: %',v_missing_identity_guard;
  end if;

  raise notice 'Audited % authenticated SECURITY DEFINER RPCs: empty search_path, no anon/PUBLIC execute, caller identity/admin guard present.',v_checked;
  raise notice E'RPC inventory (review each authorization path):\\n%',v_audited_rpc_names;
end
$test$;

rollback;
