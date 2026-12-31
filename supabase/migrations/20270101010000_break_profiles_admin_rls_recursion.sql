-- Break the profiles RLS self-reference introduced by profiles_admin_read_all.
-- The SECURITY DEFINER helper reads profiles with its owner privileges and has
-- an empty search_path; callers cannot use it to read profile rows directly.
drop policy if exists profiles_admin_read_all on public.profiles;
create policy profiles_admin_read_all
on public.profiles
for select
to authenticated
using (private.is_active_admin());

-- Use the same hardened helper for admin-wide operational read policies.
-- This avoids repeating direct RLS-protected reads of profiles in policy expressions.
drop policy if exists clinics_admin_read_all on public.clinics;
create policy clinics_admin_read_all
on public.clinics
for select
to authenticated
using (private.is_active_admin());

drop policy if exists appointments_admin_read_all on public.appointments;
create policy appointments_admin_read_all
on public.appointments
for select
to authenticated
using (private.is_active_admin());

drop policy if exists pharmacies_admin_read_all on public.pharmacies;
create policy pharmacies_admin_read_all
on public.pharmacies
for select
to authenticated
using (private.is_active_admin());

drop policy if exists delivery_jobs_admin_read_all on public.delivery_jobs;
create policy delivery_jobs_admin_read_all
on public.delivery_jobs
for select
to authenticated
using (private.is_active_admin());

drop policy if exists pharmacy_orders_admin_read_all on public.pharmacy_orders;
create policy pharmacy_orders_admin_read_all
on public.pharmacy_orders
for select
to authenticated
using (private.is_active_admin());

drop policy if exists pharmacy_quotes_admin_read_all on public.pharmacy_quotes;
create policy pharmacy_quotes_admin_read_all
on public.pharmacy_quotes
for select
to authenticated
using (private.is_active_admin());
