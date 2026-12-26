-- Restore the courier classification column consumed by dispatch, account provisioning,
-- and courier authorization checks. Existing courier profiles predate the distinction
-- and are conservatively classified as platform couriers; new partner provisioning
-- writes the explicitly approved kind.
alter table public.profiles
  add column if not exists courier_kind text;

update public.profiles
set courier_kind = 'platform'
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

create index if not exists profiles_active_platform_couriers_idx
  on public.profiles (area, id)
  where role = 'courier'::public.account_role
    and courier_kind = 'platform'
    and is_active = true;

comment on column public.profiles.courier_kind is
  'Courier operating model: platform couriers are dispatched by Mawaedak; pharmacy couriers belong to an approved pharmacy.';
