-- Avoid evaluating profiles RLS recursively from storage.objects policies.
-- The helper checks only whether the caller has any active profile.
create or replace function private.has_active_profile()
returns boolean
language sql
stable
security definer
set search_path = ''
set row_security = off
as $function$
  select exists (
    select 1
    from public.profiles p
    where p.user_id = (select auth.uid())
      and p.is_active = true
  );
$function$;

alter function private.has_active_profile() owner to postgres;
revoke all on function private.has_active_profile() from public, anon;
grant execute on function private.has_active_profile() to authenticated;

drop policy if exists mawedak_private_read_own_files on storage.objects;
create policy mawedak_private_read_own_files on storage.objects
for select to authenticated
using (
  bucket_id = 'mawedak-private-files'
  and owner_id = (select auth.uid()::text)
  and (select private.has_active_profile())
);

drop policy if exists mawedak_private_upload_own_folder on storage.objects;
create policy mawedak_private_upload_own_folder on storage.objects
for insert to authenticated
with check (
  bucket_id = 'mawedak-private-files'
  and (storage.foldername(name))[1] = (select auth.uid()::text)
  and (select private.has_active_profile())
);
