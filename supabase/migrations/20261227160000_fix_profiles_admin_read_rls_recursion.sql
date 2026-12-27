-- Break the profiles RLS self-reference introduced by the admin read policy.
-- The helper is SECURITY DEFINER, owned by postgres, and has a pinned empty search_path.
drop policy if exists profiles_admin_read_all on public.profiles;
create policy profiles_admin_read_all
on public.profiles
for select
to authenticated
using (private.is_active_admin());
