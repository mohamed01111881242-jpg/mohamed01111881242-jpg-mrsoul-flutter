-- Reconcile the profile courier-kind column present in the hosted project
-- but missing from the historical migration chain used for clean rebuilds.
alter table public.profiles
  add column if not exists courier_kind text not null default 'platform';

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conrelid='public.profiles'::regclass
      and conname='profiles_courier_kind_check'
  ) then
    alter table public.profiles
      add constraint profiles_courier_kind_check
      check (courier_kind in ('platform','pharmacy'));
  end if;
end $$;
