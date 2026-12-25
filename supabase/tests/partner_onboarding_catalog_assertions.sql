-- Partner onboarding catalog-level regression checks.
-- Run ONLY after applying the partner migrations to a disposable/staging database.
-- This script is read-only: it creates no fixtures and changes no schema/data.
do $$
declare
  missing text[];
  policy_count integer;
  trigger_count integer;
  fn_def text;
begin
  select array_agg(required_name order by required_name)
    into missing
  from (values
    ('public.role_applications'),
    ('public.partner_provisioning_events')
  ) as required(required_name)
  where to_regclass(required_name) is null;

  if missing is not null then
    raise exception 'Missing partner onboarding tables: %', array_to_string(missing, ', ');
  end if;

  select count(*) into policy_count
  from pg_policies
  where schemaname='public'
    and tablename='role_applications'
    and policyname in (
      'role_applications_submit_own',
      'role_applications_read_own_or_admin',
      'role_applications_admin_update'
    );
  if policy_count <> 3 then
    raise exception 'Expected 3 role_applications policies; found %', policy_count;
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname='public'
      and tablename='partner_provisioning_events'
      and policyname='partner_provisioning_events_admin_read'
      and cmd='SELECT'
  ) then
    raise exception 'Missing active-admin-only audit SELECT policy';
  end if;

  if exists (
    select 1 from pg_policies
    where schemaname='public'
      and tablename='partner_provisioning_events'
      and cmd in ('INSERT','UPDATE','DELETE','ALL')
  ) then
    raise exception 'Browser write policy exists on partner_provisioning_events';
  end if;

  select count(*) into trigger_count
  from pg_trigger t
  join pg_class c on c.oid=t.tgrelid
  join pg_namespace n on n.oid=c.relnamespace
  where n.nspname='public'
    and c.relname='role_applications'
    and not t.tgisinternal
    and t.tgname in (
      'role_applications_guard_review_update',
      'role_applications_audit_decision'
    );
  if trigger_count <> 2 then
    raise exception 'Expected review guard and decision audit triggers; found %', trigger_count;
  end if;

  select pg_get_functiondef(p.oid) into fn_def
  from pg_proc p join pg_namespace n on n.oid=p.pronamespace
  where n.nspname='public' and p.proname='guard_role_application_review_update';

  if fn_def is null
    or position('service_role' in fn_def)=0
    or position('provisioned' in fn_def)=0
    or position('assigned_pharmacy_id' in fn_def)=0 then
    raise exception 'Review guard does not include server-only provisioning and courier assignment protections';
  end if;

  if not exists (
    select 1 from pg_indexes
    where schemaname='public'
      and tablename='role_applications'
      and indexname='role_applications_one_open_per_user_role'
  ) then
    raise exception 'Missing one-open-application uniqueness index';
  end if;

  if not exists (
    select 1 from pg_constraint
    where conrelid='public.role_applications'::regclass
      and conname='role_application_diagnostic_license_check'
  ) then
    raise exception 'Missing diagnostic-center license/type constraint';
  end if;


  if not exists (
    select 1 from pg_indexes
    where schemaname='public'
      and tablename='pharmacies'
      and indexname='pharmacies_license_normalized_uidx'
  ) then
    raise exception 'Missing normalized pharmacy-license uniqueness index';
  end if;


  -- Delivery configuration must not be readable by ordinary authenticated users.
  if exists (
    select 1 from pg_policies
    where schemaname='public'
      and tablename='delivery_settings'
      and policyname='delivery_settings_read_authenticated'
  ) then
    raise exception 'Broad authenticated read policy remains on delivery_settings';
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname='public'
      and tablename='delivery_settings'
      and policyname='delivery_settings_admin_only'
      and cmd='ALL'
      and qual like '%is_active_admin%'
  ) then
    raise exception 'Missing active-admin-only delivery settings policy';
  end if;

  if exists (
    select 1 from pg_policies
    where schemaname='public'
      and tablename='delivery_settings'
      and policyname='delivery_settings_admin_update'
  ) then
    raise exception 'Redundant overlapping delivery settings UPDATE policy remains';
  end if;

  raise notice 'PASS: partner onboarding catalog assertions';
end $$;
