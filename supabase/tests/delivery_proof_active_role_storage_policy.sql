-- Delivery proof storage access must use active identities and must not be bypassed
-- by the bucket's generic owner-read or upload policies.
do $test$
declare
  v_proof_qual text;
  v_owner_qual text;
  v_upload_qual text;
  r record;
  v_helper_definer boolean;
  v_helper_config text[];
begin
  select qual into v_proof_qual
  from pg_policies
  where schemaname='storage'
    and tablename='objects'
    and policyname='delivery_proof_read_related'
    and cmd='SELECT';

  if v_proof_qual is null then
    raise exception 'Delivery proof read policy is missing.';
  end if;

  if v_proof_qual not ilike '%active_profile_id_for_role%'
     or v_proof_qual not ilike '%patient%'
     or v_proof_qual not ilike '%courier%'
     or v_proof_qual not ilike '%is_active_admin%'
     or v_proof_qual not ilike '%mawedak-private-files%' then
    raise exception 'Delivery proof reads must be limited to active patients, active couriers, and active admins.';
  end if;

  if v_proof_qual ilike '%public.profiles%' then
    raise exception 'Delivery proof policy must not query profiles directly.';
  end if;

  select qual into v_owner_qual
  from pg_policies
  where schemaname='storage'
    and tablename='objects'
    and policyname='mawedak_private_read_own_files'
    and cmd='SELECT';

  if v_owner_qual is null
     or v_owner_qual not ilike '%owner_id%'
     or v_owner_qual not ilike '%mawedak-private-files%'
     or v_owner_qual not ilike '%has_active_profile%'
     or v_owner_qual ilike '%public.profiles%' then
    raise exception 'Generic private-file owner reads must require an active profile.';
  end if;

  -- PostgreSQL exposes INSERT policy predicates through with_check,
  -- not qual. Read the actual upload constraint rather than a NULL USING clause.
  select with_check into v_upload_qual
  from pg_policies
  where schemaname='storage'
    and tablename='objects'
    and policyname='mawedak_private_upload_own_folder'
    and cmd='INSERT';

  if v_upload_qual is null
     or v_upload_qual not ilike '%mawedak-private-files%'
     or v_upload_qual not ilike '%auth.uid%'
     or v_upload_qual not ilike '%has_active_profile%'
     or v_upload_qual ilike '%public.profiles%' then
    raise exception 'Private-file uploads must be restricted to the caller folder and an active profile.';
  end if;

  select p.prosecdef, p.proconfig
    into v_helper_definer, v_helper_config
  from pg_proc p
  join pg_namespace n on n.oid=p.pronamespace
  where n.nspname='private' and p.proname='has_active_profile'
    and pg_get_function_identity_arguments(p.oid)='';

  if v_helper_definer is distinct from true
     or not coalesce(v_helper_config @> array['row_security=off'], false)
     or not exists (
       select 1
       from unnest(coalesce(v_helper_config, array[]::text[])) as setting
       where split_part(setting, '=', 1) = 'search_path'
         and replace(split_part(setting, '=', 2), '"', '') = ''
     )
     or not exists (
       select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
       where n.nspname='private' and p.proname='has_active_profile'
         and pg_get_userbyid(p.proowner)='postgres'
     ) then
    raise exception 'Private storage active-profile helper must be postgres-owned SECURITY DEFINER with empty search_path and row_security off.';
  end if;

  -- A third permissive SELECT policy for authenticated users could OR-bypass the
  -- two intended private-bucket policies. Fail closed if one is introduced.
  for r in
    select policyname
    from pg_policies
    where schemaname='storage'
      and tablename='objects'
      and cmd='SELECT'
      and ( 'authenticated'=any(roles) or 'public'=any(roles) )
      and policyname not in ('delivery_proof_read_related','mawedak_private_read_own_files')
  loop
    raise exception 'Unexpected authenticated/public storage SELECT policy may bypass private-file restrictions: %',r.policyname;
  end loop;

  for r in
    select policyname
    from pg_policies
    where schemaname='storage'
      and tablename='objects'
      and cmd='INSERT'
      and ( 'authenticated'=any(roles) or 'public'=any(roles) )
      and policyname<>'mawedak_private_upload_own_folder'
  loop
    raise exception 'Unexpected authenticated/public storage INSERT policy may bypass active-uploader restrictions: %',r.policyname;
  end loop;
end
$test$;
