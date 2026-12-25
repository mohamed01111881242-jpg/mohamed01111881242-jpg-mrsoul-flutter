drop policy if exists appointments_read_participant on public.appointments;
create policy appointments_read_participant
on public.appointments
for select
to authenticated
using (
  patient_id in (
    select p.id from public.profiles p
    where p.user_id = (select auth.uid())
      and p.is_active = true
      and p.role = 'patient'::public.account_role
  )
  or doctor_id in (
    select p.id from public.profiles p
    where p.user_id = (select auth.uid())
      and p.is_active = true
      and p.role = 'doctor'::public.account_role
  )
);

drop policy if exists appointments_read_active_admin on public.appointments;
create policy appointments_read_active_admin
on public.appointments
for select
to authenticated
using (
  exists (
    select 1 from public.profiles p
    where p.user_id = (select auth.uid())
      and p.role = 'admin'::public.account_role
      and p.is_active = true
  )
);