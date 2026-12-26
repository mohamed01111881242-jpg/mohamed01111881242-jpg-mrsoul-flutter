-- Revoke sensitive medical and delivery-event reads from deactivated accounts.
-- A still-valid JWT must not preserve access after the profile is disabled.
drop policy if exists prescriptions_read_parties on public.prescriptions;
create policy prescriptions_read_parties
on public.prescriptions
for select to authenticated
using (
  patient_id in (
    select p.id from public.profiles p
    where p.user_id=(select auth.uid())
      and p.role='patient'::public.account_role
      and p.is_active=true
  )
  or doctor_id in (
    select p.id from public.profiles p
    where p.user_id=(select auth.uid())
      and p.role='doctor'::public.account_role
      and p.is_active=true
  )
);

drop policy if exists prescription_items_read_parties on public.prescription_items;
create policy prescription_items_read_parties
on public.prescription_items
for select to authenticated
using (
  exists (
    select 1
    from public.prescriptions pr
    where pr.id=prescription_items.prescription_id
      and (
        pr.patient_id in (
          select p.id from public.profiles p
          where p.user_id=(select auth.uid())
            and p.role='patient'::public.account_role
            and p.is_active=true
        )
        or pr.doctor_id in (
          select p.id from public.profiles p
          where p.user_id=(select auth.uid())
            and p.role='doctor'::public.account_role
            and p.is_active=true
        )
      )
  )
);

