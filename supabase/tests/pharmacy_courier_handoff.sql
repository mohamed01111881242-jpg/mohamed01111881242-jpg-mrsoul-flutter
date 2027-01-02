-- Structural and privilege regression for the pharmacy-courier handoff workflow.
do $$
declare
  v_enabled boolean;
  v_definer boolean;
  v_config text[];
begin
  if to_regclass('public.pharmacy_couriers') is null then
    raise exception 'pharmacy_couriers registry table is missing';
  end if;
  if not exists(select 1 from information_schema.columns where table_schema='public' and table_name='delivery_stops' and column_name='pharmacy_courier_profile_id') then
    raise exception 'delivery_stops pharmacy courier assignment column is missing';
  end if;
  if not exists(select 1 from information_schema.columns where table_schema='public' and table_name='delivery_stops' and column_name='pharmacy_courier_handed_off_at') then
    raise exception 'delivery_stops pharmacy handoff timestamp is missing';
  end if;
  if to_regprocedure('public.admin_assign_pharmacy_courier_stop(uuid,uuid)') is null
    or to_regprocedure('public.admin_set_pharmacy_courier_active(uuid,boolean)') is null
    or to_regprocedure('public.pharmacy_courier_get_my_stops()') is null
    or to_regprocedure('public.pharmacy_courier_confirm_handoff(uuid)') is null then
    raise exception 'one or more pharmacy courier RPCs are missing';
  end if;
  select c.relrowsecurity into v_enabled from pg_class c where c.oid='public.pharmacy_couriers'::regclass;
  if not coalesce(v_enabled,false) then raise exception 'pharmacy_couriers RLS is not enabled'; end if;
  if has_function_privilege('anon','public.pharmacy_courier_get_my_stops()','EXECUTE')
    or has_function_privilege('anon','public.pharmacy_courier_confirm_handoff(uuid)','EXECUTE')
    or has_function_privilege('anon','public.admin_assign_pharmacy_courier_stop(uuid,uuid)','EXECUTE')
    or has_function_privilege('anon','public.admin_set_pharmacy_courier_active(uuid,boolean)','EXECUTE') then
    raise exception 'anonymous role must not execute pharmacy courier RPCs';
  end if;
  select p.prosecdef,p.proconfig into v_definer,v_config from pg_proc p
  where p.oid='public.pharmacy_courier_get_my_stops()'::regprocedure;
  if not coalesce(v_definer,false) or not coalesce(v_config @> array['search_path=""'],false) then
    raise exception 'pharmacy courier read RPC must be SECURITY DEFINER with an empty search_path';
  end if;
  if not exists(select 1 from pg_trigger where tgname='delivery_stop_requires_pharmacy_handoff' and not tgisinternal) then
    raise exception 'platform pickup handoff guard trigger is missing';
  end if;
end $$;
