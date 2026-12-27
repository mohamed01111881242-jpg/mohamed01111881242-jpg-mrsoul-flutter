-- Avoid recursive RLS evaluation on profiles. The previous admin-read policy
-- queried public.profiles from a policy on public.profiles itself, which makes
-- every authenticated profile read fail with infinite recursion.
drop policy if exists profiles_admin_read_all on public.profiles;
create policy profiles_admin_read_all
on public.profiles
for select
to authenticated
using (private.is_active_admin());
