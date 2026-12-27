begin;

select plan(10);

select ok(
  exists (
    select 1 from information_schema.tables
    where table_schema = 'public' and table_name = 'role_application_audit'
  ),
  'partner review audit table exists'
);

select ok(
  (select c.relrowsecurity from pg_class c
   where c.oid = 'public.role_application_audit'::regclass),
  'partner review audit table has RLS enabled'
);

select ok(
  exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'role_application_audit'
      and policyname = 'role_application_audit_admin_read'
      and cmd = 'SELECT'
      and qual like '%is_active_admin%'
  ),
  'only active admins receive the audit read policy'
);

select ok(
  not has_table_privilege('authenticated', 'public.role_application_audit', 'INSERT')
  and not has_table_privilege('authenticated', 'public.role_application_audit', 'UPDATE')
  and not has_table_privilege('authenticated', 'public.role_application_audit', 'DELETE'),
  'authenticated clients cannot mutate or delete audit rows'
);

select ok(
  not has_table_privilege('anon', 'public.role_application_audit', 'SELECT')
  and not has_table_privilege('anon', 'public.role_application_audit', 'INSERT'),
  'anonymous clients have no access to the partner audit table'
);

select ok(
  exists (
    select 1 from pg_trigger
    where tgrelid = 'public.role_applications'::regclass
      and tgname = 'role_application_audit_after_review_update'
      and not tgisinternal
  ),
  'review changes are captured by an AFTER UPDATE trigger'
);

select ok(
  (select p.prosecdef and coalesce(p.proconfig, array[]::text[]) @> array['search_path=""']
   from pg_proc p
   where p.oid = 'public.audit_role_application_changes()'::regprocedure),
  'audit trigger function is SECURITY DEFINER with an empty search_path'
);

select ok(
  not has_function_privilege('authenticated', 'public.audit_role_application_changes()', 'EXECUTE'),
  'authenticated clients cannot call the trigger function directly'
);

select ok(
  not has_sequence_privilege('anon', 'public.role_application_audit_id_seq', 'USAGE')
  and not has_sequence_privilege('anon', 'public.role_application_audit_id_seq', 'SELECT')
  and not has_sequence_privilege('authenticated', 'public.role_application_audit_id_seq', 'USAGE')
  and not has_sequence_privilege('authenticated', 'public.role_application_audit_id_seq', 'SELECT'),
  'anonymous and authenticated clients have no audit identity sequence privileges'
);

select ok(
  not exists (
    select 1 from information_schema.columns
    where table_schema = 'public'
      and table_name = 'role_application_audit'
      and column_name in ('full_name', 'contact_email', 'phone', 'admin_note')
  ),
  'audit schema does not duplicate applicant contact details or free-text admin notes'
);

select * from finish();
rollback;
