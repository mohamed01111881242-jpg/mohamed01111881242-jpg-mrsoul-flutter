-- Restrict prescription reads to the active patient and active treating doctor.
-- A valid but deactivated account must not retain access to historical medical records.

drop policy if exists prescriptions_read_parties on public.prescriptions;
create policy prescriptions_read_parties
on public.prescriptions
for select to authenticated
using (
  patient_id in (
    select p.id
    from public.profiles p
    where p.user_id=(select auth.uid())
      and p.role='patient'::public.account_role
      and p.is_active=true
  )
  or doctor_id in (
    select p.id
    from public.profiles p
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
    from public.prescriptions p
    where p.id=prescription_items.prescription_id
      and (
        p.patient_id in (
          select me.id
          from public.profiles me
          where me.user_id=(select auth.uid())
            and me.role='patient'::public.account_role
            and me.is_active=true
        )
        or p.doctor_id in (
          select me.id
          from public.profiles me
          where me.user_id=(select auth.uid())
            and me.role='doctor'::public.account_role
            and me.is_active=true
        )
      )
  )
);
