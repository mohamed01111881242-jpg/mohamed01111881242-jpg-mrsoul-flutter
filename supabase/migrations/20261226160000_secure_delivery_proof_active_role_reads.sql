-- Restrict private proof-of-delivery reads to active patient/courier accounts or an active admin.
-- Resolve roles through the postgres-owned helper to avoid recursive profiles RLS evaluation.
--
-- The bucket's generic owner-read policy is also tightened: otherwise it would remain
-- a permissive OR path that lets a deactivated uploader read their own proof object.

drop policy if exists delivery_proof_read_related on storage.objects;
drop policy if exists mawedak_private_read_own_files on storage.objects;

create policy mawedak_private_read_own_files on storage.objects
for select to authenticated
using (
  bucket_id='mawedak-private-files'
  and owner_id=(select auth.uid()::text)
  and exists (
    select 1
    from public.profiles p
    where p.user_id=(select auth.uid())
      and p.is_active=true
  )
);

-- Prevent disabled accounts with still-valid JWTs from continuing to upload private files.
drop policy if exists mawedak_private_upload_own_folder on storage.objects;

create policy mawedak_private_upload_own_folder on storage.objects
for insert to authenticated
with check (
  bucket_id='mawedak-private-files'
  and (storage.foldername(name))[1]=(select auth.uid()::text)
  and exists (
    select 1
    from public.profiles p
    where p.user_id=(select auth.uid())
      and p.is_active=true
  )
);

create policy delivery_proof_read_related on storage.objects
for select to authenticated
using (
  bucket_id='mawedak-private-files'
  and exists (
    select 1
    from public.delivery_jobs j
    join public.pharmacy_orders o on o.id=j.order_id
    where j.proof_of_delivery_path=objects.name
      and (
        private.is_active_admin()
        or o.patient_id=private.active_profile_id_for_role('patient'::public.account_role)
        or j.courier_profile_id=private.active_profile_id_for_role('courier'::public.account_role)
      )
  )
);
