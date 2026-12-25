-- Restore the private schema prerequisite that exists in production but was
-- created outside the recorded migration history. This must precede the
-- admin-management migration, which uses private.is_active_admin() in RLS.
create schema if not exists private;

revoke all on schema private from public, anon;
grant usage on schema private to authenticated;

create or replace function private.is_active_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select exists (
    select 1
    from public.profiles p
    where p.user_id = (select auth.uid())
      and p.role = 'admin'::public.account_role
      and p.is_active = true
  )
$function$;

revoke all on function private.is_active_admin() from public, anon;
grant execute on function private.is_active_admin() to authenticated;
