-- Delivery proof is sensitive patient data. Deactivated accounts and accounts
-- whose role no longer matches the delivery party must not retain access.
drop policy if exists delivery_proof_read_related on storage.objects;

create policy delivery_proof_read_related
on storage.objects
for select to authenticated
using (
  bucket_id = 'mawedak-private-files'
  and exists (
    select 1
    from public.delivery_jobs j
    join public.pharmacy_orders o on o.id = j.order_id
    where j.proof_of_delivery_path = objects.name
      and (
        private.is_active_admin()
        or exists (
          select 1
          from public.profiles p
          where p.id = o.patient_id
            and p.user_id = (select auth.uid())
            and p.role = 'patient'::public.account_role
            and p.is_active = true
        )
        or exists (
          select 1
          from public.profiles p
          where p.id = j.courier_profile_id
            and p.user_id = (select auth.uid())
            and p.role = 'courier'::public.account_role
            and p.is_active = true
        )
      )
  )
);
