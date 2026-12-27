-- Break the recursive profiles SELECT policy chain.
-- The previous policy queried public.profiles from a policy on public.profiles,
-- which can recurse while another RLS policy reads profile role/status.
-- private.is_active_admin() is SECURITY DEFINER with an empty search_path and
-- is owned by the database role that bypasses RLS.
drop policy if exists profiles_admin_read_all on public.profiles;

create policy profiles_admin_read_all
on public.profiles
for select
to authenticated
using (private.is_active_admin());
