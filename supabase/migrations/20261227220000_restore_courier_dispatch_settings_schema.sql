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

-- If this reconciliation is applied where historical jobs predate settings snapshots,
-- capture the current admin settings once for those rows; never overwrite an existing snapshot.
update public.delivery_jobs j
set settings_snapshot=jsonb_build_object(
  'price_per_km_piasters',ds.price_per_km_piasters,
  'courier_share_percent',ds.courier_share_percent,
  'platform_share_percent',ds.platform_share_percent,
  'courier_debt_limit_piasters',ds.courier_debt_limit_piasters,
  'minimum_delivery_fee_piasters',ds.minimum_delivery_fee_piasters,
  'maximum_delivery_fee_piasters',ds.maximum_delivery_fee_piasters,
  'gps_audit_enabled',ds.gps_audit_enabled,
  'gps_audit_threshold_km',ds.gps_audit_threshold_km,
  'cash_collection_enabled',ds.cash_collection_enabled,
  'billing_distance_source','map'
)
from public.delivery_settings ds
where ds.id=1 and j.settings_snapshot='{}'::jsonb;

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
