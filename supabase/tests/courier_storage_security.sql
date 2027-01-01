-- Read-only regression checks for private courier proof uploads and assignment-scoped access.
-- Run against a disposable database after the delivery/storage migrations.
begin;

do $test$
declare
  v_public boolean;
  v_limit bigint;
  v_mimes text[];
  v_upload_check text;
  v_related_read text;
  v_own_read text;
  v_jobs_def text;
  v_complete_def text;
begin
  select b.public,b.file_size_limit,b.allowed_mime_types
    into v_public,v_limit,v_mimes
  from storage.buckets b where b.id='mawedak-private-files';

  if not found then raise exception 'Private workflow bucket is missing.'; end if;
  if v_public is distinct from false then raise exception 'Workflow bucket must remain private.'; end if;
  if v_limit is null or v_limit>10485760 then raise exception 'Workflow bucket size limit must be at most 10 MiB.'; end if;
  if not (v_mimes @> array['image/jpeg','image/png','image/webp']::text[]) then
    raise exception 'Workflow bucket must allow supported proof image types.';
  end if;

  select with_check into v_upload_check
  from pg_policies
  where schemaname='storage' and tablename='objects'
    and policyname='mawedak_private_upload_own_folder' and cmd='INSERT';
  if v_upload_check is null
     or v_upload_check not like '%bucket_id%'
     or v_upload_check not like '%auth.uid%'
     or v_upload_check not like '%foldername%' then
    raise exception 'Private uploads must be restricted to the authenticated user folder.';
  end if;

  select qual into v_own_read
  from pg_policies
  where schemaname='storage' and tablename='objects'
    and policyname='mawedak_private_read_own_files' and cmd='SELECT';
  if v_own_read is null or v_own_read not like '%owner_id%' or v_own_read not like '%auth.uid%' then
    raise exception 'Private own-file reads must be owner-scoped.';
  end if;

  select qual into v_related_read
  from pg_policies
  where schemaname='storage' and tablename='objects'
    and policyname='delivery_proof_read_related' and cmd='SELECT';
  if v_related_read is null
     or v_related_read not like '%delivery_jobs%'
     or v_related_read not like '%courier_profile_id%'
     or v_related_read not like '%patient_id%'
     or v_related_read not like '%is_active_admin%' then
    raise exception 'Delivery proof reads must be limited to related patient, assigned courier, or active admin.';
  end if;

  if exists(
    select 1 from pg_policies
    where schemaname='storage' and tablename='objects'
      and 'anon'=any(roles::text[]) and cmd in ('SELECT','INSERT','UPDATE','DELETE')
  ) then raise exception 'Anonymous storage access must not be enabled.'; end if;

  select pg_get_functiondef(p.oid) into v_jobs_def
  from pg_proc p join pg_namespace n on n.oid=p.pronamespace
  where n.nspname='public' and p.proname='courier_get_my_delivery_jobs';
  if v_jobs_def is null
     or v_jobs_def not like '%courier_profile_id=v_courier_id%'
     or v_jobs_def not like '%auth.uid%' then
    raise exception 'Courier job list must filter to the authenticated courier assignment.';
  end if;

  select pg_get_functiondef(p.oid) into v_complete_def
  from pg_proc p join pg_namespace n on n.oid=p.pronamespace
  where n.nspname='public' and p.proname='courier_complete_delivery';
  if v_complete_def is null
     or v_complete_def not like '%owner_id=auth.uid()::text%'
     or v_complete_def not like '%delivery-proof/%'
     or v_complete_def not like '%courier_profile_id=v_courier_id%' then
    raise exception 'Delivery completion must verify assigned courier and owned proof path.';
  end if;
end
$test$;

rollback;
