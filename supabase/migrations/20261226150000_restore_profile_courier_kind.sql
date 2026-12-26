-- Restore the courier classification column consumed by dispatch, account provisioning,
-- and courier authorization checks. Existing pharmacy assignments are preserved;
-- unassigned legacy courier profiles are classified as platform couriers.
alter table public.profiles
  add column if not exists courier_kind text not null default 'platform';

-- Partner provisioning also records pharmacy-owned couriers in this relation.
-- The original partner approval flow referenced it before a table migration existed.
create table if not exists public.pharmacy_couriers (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid not null unique references public.profiles(id) on delete cascade,
  pharmacy_id uuid not null references public.pharmacies(id) on delete cascade,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);

update public.profiles p
set courier_kind = case
  when exists (
    select 1 from public.pharmacy_couriers pc
    where pc.profile_id = p.id
  ) then 'pharmacy'
  else coalesce(p.courier_kind, 'platform')
end
where p.role = 'courier'::public.account_role;

alter table public.profiles
  alter column courier_kind set default 'platform',
  alter column courier_kind set not null;

alter table public.profiles
  drop constraint if exists profiles_courier_kind_role_check;
alter table public.profiles
  drop constraint if exists profiles_courier_kind_check;
alter table public.profiles
  add constraint profiles_courier_kind_check
  check (
    (role = 'courier'::public.account_role and courier_kind in ('platform','pharmacy'))
    or (role <> 'courier'::public.account_role and courier_kind = 'platform')
  );

create index if not exists pharmacy_couriers_pharmacy_idx
  on public.pharmacy_couriers (pharmacy_id, profile_id);

alter table public.pharmacy_couriers enable row level security;
revoke all on public.pharmacy_couriers from public, anon;
grant select, insert, update, delete on public.pharmacy_couriers to authenticated;

drop policy if exists pharmacy_couriers_read_related on public.pharmacy_couriers;
drop policy if exists pharmacy_couriers_admin_manage on public.pharmacy_couriers;
drop policy if exists pharmacy_couriers_pharmacy_owner_read on public.pharmacy_couriers;
drop policy if exists pharmacy_couriers_self_read on public.pharmacy_couriers;

create policy pharmacy_couriers_admin_manage
on public.pharmacy_couriers
for all to authenticated
using (private.is_active_admin())
with check (private.is_active_admin());

create policy pharmacy_couriers_pharmacy_owner_read
on public.pharmacy_couriers
for select to authenticated
using (
  exists (
    select 1
    from public.pharmacies ph
    join public.profiles owner_profile on owner_profile.id = ph.profile_id
    where ph.id = pharmacy_couriers.pharmacy_id
      and owner_profile.user_id = (select auth.uid())
      and owner_profile.role = 'pharmacy'::public.account_role
      and owner_profile.is_active = true
  )
);

create policy pharmacy_couriers_self_read
on public.pharmacy_couriers
for select to authenticated
using (
  exists (
    select 1
    from public.profiles me
    where me.id = pharmacy_couriers.profile_id
      and me.user_id = (select auth.uid())
      and me.role = 'courier'::public.account_role
      and me.is_active = true
  )
);

create index if not exists profiles_active_platform_couriers_idx
  on public.profiles (area, id)
  where role = 'courier'::public.account_role
    and courier_kind = 'platform'
    and is_active = true;

comment on column public.profiles.courier_kind is
  'Courier operating model: platform couriers are dispatched by Mawaedak; pharmacy couriers belong to an approved pharmacy.';
