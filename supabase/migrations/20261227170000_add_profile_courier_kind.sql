-- Persist the courier operating model on profiles.
-- Partner provisioning and courier dispatch both read/write this field.
alter table public.profiles
  add column if not exists courier_kind text not null default 'platform';

do $migration$
begin
  if not exists (
    select 1 from pg_constraint
    where conrelid = 'public.profiles'::regclass
      and conname = 'profiles_courier_kind_check'
  ) then
    alter table public.profiles
      add constraint profiles_courier_kind_check
      check (courier_kind in ('platform', 'pharmacy'));
  end if;
end;
$migration$;

create index if not exists profiles_active_courier_kind_area_idx
  on public.profiles (courier_kind, area)
  where role = 'courier' and is_active;
