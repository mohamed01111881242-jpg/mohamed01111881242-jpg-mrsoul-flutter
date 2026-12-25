
drop policy if exists profiles_create_patient_self on public.profiles;
create policy profiles_create_patient_self
on public.profiles
for insert
to authenticated
with check (
  user_id = (select auth.uid())
  and role = 'patient'::account_role
  and is_active = true
);
