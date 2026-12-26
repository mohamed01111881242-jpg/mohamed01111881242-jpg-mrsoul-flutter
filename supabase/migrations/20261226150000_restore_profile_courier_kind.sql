-- Restore the courier classification column consumed by dispatch, account provisioning,
-- and courier authorization checks. Existing courier profiles predate the distinction
-- and are conservatively classified as platform couriers; new partner provisioning
-- writes the explicitly approved kind.
alter table public.profiles
  add column if not exists courier_kind text;

-- Partner provisioning also records pharmacy-owned couriers in this relation.
-- The original partner approval flow referenced it before a table migration existed.
create table if not exists public.pharmacy_couriers (
  profile_id uuid primary key references public.profiles(id) on delete restrict,
  pharmacy_id uuid not null references public.pharmacies(id) on delete restrict,
  created_by uuid not null references public.profiles(id) on delete restrict,
  created_at timestamptz not null default now()
);

update public.profiles
set courier_kind = case
  when exists (
    select 1 from public.pharmacy_couriers pc
    where pc.profile_id = profiles.id
  ) then 'pharmacy'
  else 'platform'
end
where role = 'courier'::public.account_role
  and courier_kind is null;

update public.profiles
set courier_kind = null
where role <> 'courier'::public.account_role
  and courier_kind is not null;

do $migration$
begin
  if not exists (
    select 1
    from pg_constraint
    where conrelid = 'public.profiles'::regclass
      and conname = 'profiles_courier_kind_role_check'
  ) then
    alter table public.profiles
      add constraint profiles_courier_kind_role_check
      check (
        (role = 'courier'::public.account_role and courier_kind is not null and courier_kind in ('platform','pharmacy'))
        or
        (role <> 'courier'::public.account_role and courier_kind is null)
      );
  end if;
end
$migration$;

create index if not exists pharmacy_couriers_pharmacy_idx
  on public.pharmacy_couriers (pharmacy_id, profile_id);

alter table public.pharmacy_couriers enable row level security;
revoke all on public.pharmacy_couriers from public, anon;
revoke insert, update, delete, truncate on public.pharmacy_couriers from authenticated;
grant select on public.pharmacy_couriers to authenticated;

drop policy if exists pharmacy_couriers_read_related on public.pharmacy_couriers;
create policy pharmacy_couriers_read_related
on public.pharmacy_couriers
for select to authenticated
using (
  private.is_active_admin()
  or profile_id in (
    select p.id from public.profiles p
    where p.user_id = (select auth.uid())
      and p.role = 'courier'::public.account_role
      and p.is_active = true
  )
  or pharmacy_id in (
    select ph.id
    from public.pharmacies ph
    join public.profiles p on p.id = ph.profile_id
    where p.user_id = (select auth.uid())
      and p.role = 'pharmacy'::public.account_role
      and p.is_active = true
  )
);

create index if not exists profiles_active_platform_couriers_idx
  on public.profiles (area, id)
  where role = 'courier'::public.account_role
    and courier_kind = 'platform'
    and is_active = true;

comment on column public.profiles.courier_kind is
  'Courier operating model: platform couriers are dispatched by Mawaedak; pharmacy couriers belong to an approved pharmacy.';
