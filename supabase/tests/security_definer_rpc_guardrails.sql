-- Every authenticated-callable SECURITY DEFINER RPC must be role-scoped,
-- use a hardened search_path, and remain unavailable to anon/PUBLIC.
do $test$
declare
  r record;
  v_def text;
  v_count integer := 0;
begin
  for r in
    select p.oid,p.proname,p.proconfig
    from pg_proc p
    join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public'
      and p.prosecdef
      and has_function_privilege('authenticated',p.oid,'EXECUTE')
  loop
    v_count := v_count + 1;
    v_def := lower(pg_get_functiondef(r.oid));

    if has_function_privilege('anon',r.oid,'EXECUTE')
       or has_function_privilege('public',r.oid,'EXECUTE') then
      raise exception 'Authenticated SECURITY DEFINER RPC % is also executable by anon/PUBLIC.',r.proname;
    end if;

    if not coalesce(r.proconfig @> array['search_path=""'],false) then
      raise exception 'SECURITY DEFINER RPC % must use an empty search_path.',r.proname;
    end if;

    if r.proname like 'admin\_%' escape '\' then
      if position('private.is_active_admin()' in v_def)=0 then
        raise exception 'Admin RPC % is missing the active-admin authorization guard.',r.proname;
      end if;
    elsif r.proname='get_support_ticket_contact' then
      if position('private.is_active_admin()' in v_def)=0
         or position('private.is_active_support_agent()' in v_def)=0
         or position('private.can_access_support_ticket' in v_def)=0 then
        raise exception 'Support contact RPC is missing its scoped admin/support authorization guard.';
      end if;
    elsif r.proname like 'courier\_%' escape '\' then
      if position('auth.uid()' in v_def)=0
         or position('courier' in v_def)=0
         or position('is_active' in v_def)=0 then
        raise exception 'Courier RPC % is missing an authenticated active-courier guard.',r.proname;
      end if;
    elsif r.proname like 'doctor\_%' escape '\' then
      if position('auth.uid()' in v_def)=0
         or position('doctor' in v_def)=0
         or position('is_active' in v_def)=0 then
        raise exception 'Doctor RPC % is missing an authenticated active-doctor guard.',r.proname;
      end if;
    elsif r.proname like 'pharmacy\_%' escape '\' then
      if position('auth.uid()' in v_def)=0
         or position('pharmacy' in v_def)=0
         or position('is_active' in v_def)=0 then
        raise exception 'Pharmacy RPC % is missing an authenticated active-pharmacy guard.',r.proname;
      end if;
    elsif r.proname like 'patient\_%' escape '\'
       or r.proname like 'get_patient\_%' escape '\'
       or r.proname like 'create_patient\_%' escape '\' then
      if position('auth.uid()' in v_def)=0
         or position('patient' in v_def)=0
         or position('is_active' in v_def)=0 then
        raise exception 'Patient RPC % is missing an authenticated active-patient guard.',r.proname;
      end if;
    else
      raise exception 'Unclassified authenticated SECURITY DEFINER RPC requires manual authorization review: %.',r.proname;
    end if;
  end loop;

  if v_count < 20 then
    raise exception 'Unexpectedly few authenticated SECURITY DEFINER RPCs passed the authorization audit: %.',v_count;
  end if;
end
$test$;
