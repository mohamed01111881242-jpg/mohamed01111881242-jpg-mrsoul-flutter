
alter table public.delivery_settings
  add column if not exists minimum_delivery_fee_piasters integer not null default 0 check (minimum_delivery_fee_piasters >= 0),
  add column if not exists maximum_delivery_fee_piasters integer check (maximum_delivery_fee_piasters is null or maximum_delivery_fee_piasters >= 0),
  add column if not exists booking_enabled boolean not null default true,
  add column if not exists pharmacy_orders_enabled boolean not null default true,
  add column if not exists service_area text not null default 'العبور',
  add column if not exists updated_by uuid references auth.users(id);

create table if not exists public.admin_settings_audit (
  id bigint generated always as identity primary key,
  setting_table text not null,
  setting_id integer not null,
  old_values jsonb,
  new_values jsonb,
  changed_by uuid references auth.users(id),
  changed_at timestamptz not null default now()
);

alter table public.admin_settings_audit enable row level security;

create policy "delivery_settings_admin_update"
on public.delivery_settings
for update to authenticated
using (
  exists (
    select 1 from public.profiles p
    where p.user_id = (select auth.uid())
      and p.role = 'admin'
      and p.is_active = true
  )
)
with check (
  exists (
    select 1 from public.profiles p
    where p.user_id = (select auth.uid())
      and p.role = 'admin'
      and p.is_active = true
  )
);

grant update on public.delivery_settings to authenticated;

create policy "settings_audit_admin_read"
on public.admin_settings_audit
for select to authenticated
using (
  exists (
    select 1 from public.profiles p
    where p.user_id = (select auth.uid())
      and p.role = 'admin'
      and p.is_active = true
  )
);

create or replace function public.audit_delivery_settings_changes()
returns trigger
language plpgsql
as $$
begin
  insert into public.admin_settings_audit
    (setting_table, setting_id, old_values, new_values, changed_by)
  values
    ('delivery_settings', new.id, to_jsonb(old), to_jsonb(new), auth.uid());
  return new;
end;
$$;

drop trigger if exists delivery_settings_audit_trigger on public.delivery_settings;
create trigger delivery_settings_audit_trigger
after update on public.delivery_settings
for each row execute function public.audit_delivery_settings_changes();
