-- Preserve the existing role_applications policy logic while evaluating
-- auth.uid()/auth.jwt() once per statement instead of once per candidate row.
-- This is a performance-only rewrite; it does not broaden any role or row scope.

drop policy if exists role_applications_admin_update on public.role_applications;
create policy role_applications_admin_update
on public.role_applications
for update
to authenticated
using (private.is_active_admin())
with check (
  private.is_active_admin()
  and reviewed_by = (
    select p.id
    from public.profiles p
    where p.user_id = (select auth.uid())
      and p.role = 'admin'::public.account_role
      and p.is_active = true
  )
);

drop policy if exists role_applications_read_own_or_admin on public.role_applications;
create policy role_applications_read_own_or_admin
on public.role_applications
for select
to authenticated
using (
  user_id = (select auth.uid())
  or private.is_active_admin()
);

drop policy if exists role_applications_submit_own on public.role_applications;
create policy role_applications_submit_own
on public.role_applications
for insert
to authenticated
with check (
  user_id = (select auth.uid())
  and lower(contact_email) = lower(coalesce(((select auth.jwt()) ->> 'email'::text), ''::text))
  and status = 'pending'::text
  and reviewed_by is null
  and reviewed_at is null
  and admin_note is null
  and courier_kind is null
  and assigned_pharmacy_id is null
);
