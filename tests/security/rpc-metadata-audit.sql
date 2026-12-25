-- Read-only audit of public SECURITY DEFINER RPC grants and search_path.
-- Safe for metadata inspection. This does NOT prove runtime role authorization.
select
  p.oid::regprocedure::text as function_signature,
  has_function_privilege('anon', p.oid, 'EXECUTE') as anon_can_execute,
  has_function_privilege('authenticated', p.oid, 'EXECUTE') as authenticated_can_execute,
  p.proconfig as function_settings,
  case
    when p.proconfig is not null
     and exists (select 1 from unnest(p.proconfig) cfg where cfg = 'search_path=""')
    then true else false
  end as has_empty_search_path
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public'
  and p.prosecdef
order by 1;

-- Summary counts for the release checklist.
select
  count(*) as public_security_definer_functions,
  count(*) filter (where has_function_privilege('anon', p.oid, 'EXECUTE')) as anon_callable,
  count(*) filter (where has_function_privilege('authenticated', p.oid, 'EXECUTE')) as authenticated_callable,
  count(*) filter (
    where has_function_privilege('authenticated', p.oid, 'EXECUTE')
      and exists (select 1 from unnest(coalesce(p.proconfig, array[]::text[])) cfg where cfg = 'search_path=""')
  ) as authenticated_callable_with_empty_search_path
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public'
  and p.prosecdef;
