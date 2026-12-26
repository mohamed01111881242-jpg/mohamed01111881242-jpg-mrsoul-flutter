-- Restrict private proof-of-delivery reads to active patient/courier accounts or an active admin.
-- Resolve roles through the postgres-owned helper to avoid recursive profiles RLS evaluation.

drop policy if exists delivery_proof_read_related on storage.objects;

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
