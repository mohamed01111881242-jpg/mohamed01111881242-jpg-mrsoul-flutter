-- Restore dispatch/runtime settings consumed by the admin and courier RPCs.
-- Additive defaults preserve existing delivery settings and keep map distance as the only billing source.
alter table public.delivery_settings
  add column if not exists gps_audit_enabled boolean not null default true,
  add column if not exists gps_audit_threshold_km numeric(8,2) not null default 2.00,
  add column if not exists cash_collection_enabled boolean not null default true;

do $migration$
begin
  if not exists (
    select 1 from pg_constraint
    where conrelid='public.delivery_settings'::regclass
      and conname='delivery_settings_gps_audit_threshold_nonnegative'
  ) then
    alter table public.delivery_settings
      add constraint delivery_settings_gps_audit_threshold_nonnegative
      check (gps_audit_threshold_km >= 0);
  end if;
end
$migration$;

alter table public.delivery_jobs
  add column if not exists billing_distance_source text not null default 'map',
  add column if not exists settings_snapshot jsonb not null default '{}'::jsonb;

do $migration$
begin
  if not exists (
    select 1 from pg_constraint
    where conrelid='public.delivery_jobs'::regclass
      and conname='delivery_jobs_billing_distance_source_map_only'
  ) then
    alter table public.delivery_jobs
      add constraint delivery_jobs_billing_distance_source_map_only
      check (billing_distance_source = 'map');
  end if;
  if not exists (
    select 1 from pg_constraint
    where conrelid='public.delivery_jobs'::regclass
      and conname='delivery_jobs_settings_snapshot_object'
  ) then
    alter table public.delivery_jobs
      add constraint delivery_jobs_settings_snapshot_object
      check (jsonb_typeof(settings_snapshot) = 'object');
  end if;
end
$migration$;
