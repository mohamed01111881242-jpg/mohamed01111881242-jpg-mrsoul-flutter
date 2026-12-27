-- Restore the exact delivery-job columns consumed by courier dispatch and route RPCs.
-- The hosted project already has these externally provisioned fields; this tracked
-- migration makes clean replay environments match their authoritative defaults,
-- nullability, and map-only billing invariant without changing existing values.
alter table public.delivery_jobs
  add column if not exists billing_distance_source text not null default 'map',
  add column if not exists settings_snapshot jsonb not null default '{}'::jsonb;

alter table public.delivery_jobs
  alter column billing_distance_source set default 'map',
  alter column settings_snapshot set default '{}'::jsonb;

update public.delivery_jobs
set billing_distance_source='map'
where billing_distance_source is null;

update public.delivery_jobs
set settings_snapshot='{}'::jsonb
where settings_snapshot is null;

alter table public.delivery_jobs
  alter column billing_distance_source set not null,
  alter column settings_snapshot set not null;

do $constraint$
begin
  if not exists (
    select 1 from pg_constraint
    where conrelid='public.delivery_jobs'::regclass
      and conname='delivery_jobs_billing_distance_source_check'
  ) then
    alter table public.delivery_jobs
      add constraint delivery_jobs_billing_distance_source_check
      check (billing_distance_source='map');
  end if;
end
$constraint$;

comment on column public.delivery_jobs.billing_distance_source is
  'Source used for delivery fee calculation; map distance is authoritative for billing.';
comment on column public.delivery_jobs.settings_snapshot is
  'Immutable delivery settings captured at dispatch; empty object on legacy rows without a trustworthy historical snapshot. The start RPC fails closed unless all required settings are present.';
