-- Restore courier classification on provider profiles.
-- Partner applications already capture this value, and courier dispatch/route
-- RPCs depend on it. Keep non-courier profiles unclassified.
alter table public.profiles
  add column if not exists courier_kind text;

update public.profiles
set courier_kind = 'platform'
where role = 'courier'::public.account_role
  and courier_kind is null;

alter table public.profiles
  drop constraint if exists profiles_courier_kind_role_check;

alter table public.profiles
  add constraint profiles_courier_kind_role_check
  check (
    (role <> 'courier'::public.account_role and courier_kind is null)
    or
    (role = 'courier'::public.account_role and courier_kind in ('platform','pharmacy'))
  );

create index if not exists profiles_active_courier_kind_area_idx
  on public.profiles(area, courier_kind)
  where role = 'courier'::public.account_role and is_active = true;
