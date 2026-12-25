
create table if not exists public.commission_settings (
  id integer primary key default 1 check (id = 1),
  clinic_fixed_fee_piasters integer not null default 1000 check (clinic_fixed_fee_piasters >= 0),
  pharmacy_fixed_fee_piasters integer not null default 1000 check (pharmacy_fixed_fee_piasters >= 0),
  collection_enabled boolean not null default false check (collection_enabled = false),
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users(id)
);
insert into public.commission_settings (id) values (1) on conflict (id) do nothing;

create table if not exists public.commission_ledger (
  id uuid primary key default gen_random_uuid(),
  source_type text not null check (source_type in ('clinic_booking','pharmacy_order')),
  source_id uuid not null,
  partner_profile_id uuid references public.profiles(id),
  fixed_fee_piasters integer not null check (fixed_fee_piasters >= 0),
  status text not null default 'pending_review'
    check (status in ('pending_review','reviewed','approved','settled','void')),
  calculated_at timestamptz not null default now(),
  reviewed_at timestamptz,
  settled_at timestamptz,
  notes text,
  unique (source_type, source_id)
);

create table if not exists public.commission_settings_audit (
  id bigint generated always as identity primary key,
  old_values jsonb,
  new_values jsonb not null,
  changed_by uuid references auth.users(id),
  changed_at timestamptz not null default now()
);

alter table public.commission_settings enable row level security;
alter table public.commission_ledger enable row level security;
alter table public.commission_settings_audit enable row level security;

drop policy if exists commission_settings_admin_read on public.commission_settings;
create policy commission_settings_admin_read on public.commission_settings
for select to authenticated
using (exists (select 1 from public.profiles p where p.user_id = (select auth.uid()) and p.role = 'admin'::account_role and p.is_active = true));

drop policy if exists commission_settings_admin_update on public.commission_settings;
create policy commission_settings_admin_update on public.commission_settings
for update to authenticated
using (exists (select 1 from public.profiles p where p.user_id = (select auth.uid()) and p.role = 'admin'::account_role and p.is_active = true))
with check (exists (select 1 from public.profiles p where p.user_id = (select auth.uid()) and p.role = 'admin'::account_role and p.is_active = true) and collection_enabled = false);

drop policy if exists commission_ledger_admin_read on public.commission_ledger;
create policy commission_ledger_admin_read on public.commission_ledger
for select to authenticated
using (exists (select 1 from public.profiles p where p.user_id = (select auth.uid()) and p.role = 'admin'::account_role and p.is_active = true));

drop policy if exists commission_settings_audit_admin_read on public.commission_settings_audit;
create policy commission_settings_audit_admin_read on public.commission_settings_audit
for select to authenticated
using (exists (select 1 from public.profiles p where p.user_id = (select auth.uid()) and p.role = 'admin'::account_role and p.is_active = true));

revoke all on public.commission_settings from anon;
revoke all on public.commission_ledger from anon, authenticated;
grant select, update on public.commission_settings to authenticated;
grant select on public.commission_ledger to authenticated;
grant select on public.commission_settings_audit to authenticated;
