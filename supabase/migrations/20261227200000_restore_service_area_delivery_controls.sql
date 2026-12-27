-- Restore service-area delivery controls consumed by pharmacy and courier workflows.
-- Existing areas remain closed to delivery until an administrator explicitly enables them.
alter table public.service_areas
  add column if not exists pharmacy_orders_enabled boolean not null default false,
  add column if not exists delivery_enabled boolean not null default false,
  add column if not exists courier_model text not null default 'mixed';

do $migration$
begin
  if not exists (
    select 1 from pg_constraint
    where conrelid = 'public.service_areas'::regclass
      and conname = 'service_areas_courier_model_check'
  ) then
    alter table public.service_areas
      add constraint service_areas_courier_model_check
      check (courier_model in ('platform_only','pharmacy_only','mixed'));
  end if;
end;
$migration$;

create index if not exists service_areas_delivery_active_idx
  on public.service_areas (name)
  where is_active and delivery_enabled;

comment on column public.service_areas.pharmacy_orders_enabled is
  'Whether active pharmacies in this area may receive prescription orders.';
comment on column public.service_areas.delivery_enabled is
  'Whether prescription delivery and courier dispatch are enabled in this area.';
comment on column public.service_areas.courier_model is
  'Allowed courier operating model: platform_only, pharmacy_only, or mixed.';
