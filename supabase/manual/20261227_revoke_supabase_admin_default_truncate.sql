-- Run this script while connected as supabase_admin (or a role that is
-- a member of supabase_admin). The project's postgres role cannot alter
-- supabase_admin's default privileges.
alter default privileges for role supabase_admin in schema public
  revoke truncate on tables from anon, authenticated;

-- Verify after execution:
select
  owner_role.rolname as default_acl_owner,
  grantee.rolname as grantee,
  a.privilege_type
from pg_default_acl d
join pg_namespace n on n.oid = d.defaclnamespace
cross join lateral aclexplode(d.defaclacl) a
join pg_roles owner_role on owner_role.oid = d.defaclrole
join pg_roles grantee on grantee.oid = a.grantee
where n.nspname = 'public'
  and owner_role.rolname = 'supabase_admin'
  and grantee.rolname in ('anon', 'authenticated')
  and a.privilege_type = 'TRUNCATE';
