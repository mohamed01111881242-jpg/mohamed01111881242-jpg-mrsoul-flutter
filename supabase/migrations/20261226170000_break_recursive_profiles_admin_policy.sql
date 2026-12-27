-- Break recursive RLS evaluation caused by admin-read policies querying profiles directly.
-- SECURITY DEFINER + postgres ownership + row_security=off makes the identity check
-- independent from profiles SELECT policies.

create or replace function private.is_active_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
set row_security = off
as $function$
  select exists (
    select 1
    from public.profiles p
    where p.user_id=(select auth.uid())
      and p.role='admin'::public.account_role
      and p.is_active=true
  );
$function$;

alter function private.is_active_admin() owner to postgres;
revoke all on function private.is_active_admin() from public, anon;
grant execute on function private.is_active_admin() to authenticated;

-- Replace every admin read policy from the original policy set that queried
-- public.profiles directly. This matters even for non-admin callers because
-- PostgreSQL combines permissive policies with OR and evaluates all branches.
drop policy if exists profiles_admin_read_all on public.profiles;
create policy profiles_admin_read_all on public.profiles
for select to authenticated
using (private.is_active_admin());

drop policy if exists clinics_admin_read_all on public.clinics;
create policy clinics_admin_read_all on public.clinics
for select to authenticated
using (private.is_active_admin());

drop policy if exists appointments_admin_read_all on public.appointments;
create policy appointments_admin_read_all on public.appointments
for select to authenticated
using (private.is_active_admin());

drop policy if exists pharmacies_admin_read_all on public.pharmacies;
create policy pharmacies_admin_read_all on public.pharmacies
for select to authenticated
using (private.is_active_admin());

drop policy if exists delivery_jobs_admin_read_all on public.delivery_jobs;
create policy delivery_jobs_admin_read_all on public.delivery_jobs
for select to authenticated
using (private.is_active_admin());

drop policy if exists pharmacy_orders_admin_read_all on public.pharmacy_orders;
create policy pharmacy_orders_admin_read_all on public.pharmacy_orders
for select to authenticated
using (private.is_active_admin());

drop policy if exists pharmacy_quotes_admin_read_all on public.pharmacy_quotes;
create policy pharmacy_quotes_admin_read_all on public.pharmacy_quotes
for select to authenticated
using (private.is_active_admin());
