-- Require active, correctly-typed accounts before reading delivery proof files.
drop policy if exists delivery_proof_read_related on storage.objects;

create policy delivery_proof_read_related
on storage.objects
for select
to authenticated
using (
  bucket_id = 'mawedak-private-files'
  and exists (
    select 1
    from public.delivery_jobs j
    join public.pharmacy_orders o on o.id = j.order_id
    where j.proof_of_delivery_path = objects.name
      and (
        private.is_active_admin()
        or o.patient_id in (
          select p.id
          from public.profiles p
          where p.user_id = (select auth.uid())
            and p.role = 'patient'::public.account_role
            and p.is_active = true
        )
        or j.courier_profile_id in (
          select p.id
          from public.profiles p
          where p.user_id = (select auth.uid())
            and p.role = 'courier'::public.account_role
            and p.is_active = true
        )
      )
  )
);

comment on policy delivery_proof_read_related on storage.objects is
'Private delivery proof is readable only by an active admin, the active patient on the order, or the active courier assigned to the job.';
