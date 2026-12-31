-- Require an active account with the correct role before reading prescription PHI.
-- Existing policies matched auth.uid() but did not reject deactivated profiles.
drop policy if exists prescriptions_read_parties on public.prescriptions;
create policy prescriptions_read_parties
on public.prescriptions
for select
to authenticated
using (
  exists (
    select 1
    from public.profiles p
    where p.id = prescriptions.patient_id
      and p.user_id = (select auth.uid())
      and p.role = 'patient'::public.account_role
      and p.is_active = true
  )
  or exists (
    select 1
    from public.profiles d
    where d.id = prescriptions.doctor_id
      and d.user_id = (select auth.uid())
      and d.role = 'doctor'::public.account_role
      and d.is_active = true
  )
);

drop policy if exists prescription_items_read_parties on public.prescription_items;
create policy prescription_items_read_parties
on public.prescription_items
for select
to authenticated
using (
  exists (
    select 1
    from public.prescriptions rx
    join public.profiles p
      on p.id = rx.patient_id
     and p.user_id = (select auth.uid())
     and p.role = 'patient'::public.account_role
     and p.is_active = true
    where rx.id = prescription_items.prescription_id
  )
  or exists (
    select 1
    from public.prescriptions rx
    join public.profiles d
      on d.id = rx.doctor_id
     and d.user_id = (select auth.uid())
     and d.role = 'doctor'::public.account_role
     and d.is_active = true
    where rx.id = prescription_items.prescription_id
  )
);
