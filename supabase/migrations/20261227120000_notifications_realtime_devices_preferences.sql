-- Account-scoped notification devices and preferences.
-- The live project has already received this migration; this file keeps the
-- repository's migration history reproducible for isolated environments.

create table if not exists public.notification_devices (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid not null references public.profiles(id) on delete cascade,
  provider text not null check (provider in ('fcm','web_push')),
  platform text not null check (platform in ('web','android','ios')),
  push_token text not null,
  device_label text,
  is_active boolean not null default true,
  last_seen_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint notification_devices_token_provider_unique unique (provider, push_token)
);

create index if not exists notification_devices_profile_active_idx
  on public.notification_devices(profile_id, is_active);

create table if not exists public.notification_preferences (
  profile_id uuid primary key references public.profiles(id) on delete cascade,
  in_app_enabled boolean not null default true,
  push_enabled boolean not null default false,
  sound_enabled boolean not null default true,
  appointment_updates boolean not null default true,
  prescription_updates boolean not null default true,
  pharmacy_updates boolean not null default true,
  delivery_updates boolean not null default true,
  account_security_updates boolean not null default true,
  system_announcements boolean not null default true,
  marketing_updates boolean not null default false,
  quiet_hours_enabled boolean not null default false,
  quiet_hours_start time not null default '22:00',
  quiet_hours_end time not null default '08:00',
  timezone text not null default 'Africa/Cairo',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint notification_preferences_timezone_nonempty
    check (length(trim(timezone)) between 1 and 64)
);

alter table public.notification_devices enable row level security;
alter table public.notification_preferences enable row level security;

revoke all on table public.notification_devices from anon, public;
revoke all on table public.notification_preferences from anon, public;
revoke all on table public.notification_devices from authenticated;
revoke all on table public.notification_preferences from authenticated;
grant select, insert, update, delete on table public.notification_devices to authenticated;
grant select, insert, update, delete on table public.notification_preferences to authenticated;

do $$
begin
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='notification_devices' and policyname='notification_devices_owner_select') then
    create policy notification_devices_owner_select on public.notification_devices for select to authenticated
      using (exists (select 1 from public.profiles p where p.id=notification_devices.profile_id and p.user_id=(select auth.uid()) and p.is_active=true));
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='notification_devices' and policyname='notification_devices_owner_insert') then
    create policy notification_devices_owner_insert on public.notification_devices for insert to authenticated
      with check (exists (select 1 from public.profiles p where p.id=notification_devices.profile_id and p.user_id=(select auth.uid()) and p.is_active=true));
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='notification_devices' and policyname='notification_devices_owner_update') then
    create policy notification_devices_owner_update on public.notification_devices for update to authenticated
      using (exists (select 1 from public.profiles p where p.id=notification_devices.profile_id and p.user_id=(select auth.uid()) and p.is_active=true))
      with check (exists (select 1 from public.profiles p where p.id=notification_devices.profile_id and p.user_id=(select auth.uid()) and p.is_active=true));
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='notification_devices' and policyname='notification_devices_owner_delete') then
    create policy notification_devices_owner_delete on public.notification_devices for delete to authenticated
      using (exists (select 1 from public.profiles p where p.id=notification_devices.profile_id and p.user_id=(select auth.uid()) and p.is_active=true));
  end if;

  if not exists (select 1 from pg_policies where schemaname='public' and tablename='notification_preferences' and policyname='notification_preferences_owner_select') then
    create policy notification_preferences_owner_select on public.notification_preferences for select to authenticated
      using (exists (select 1 from public.profiles p where p.id=notification_preferences.profile_id and p.user_id=(select auth.uid()) and p.is_active=true));
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='notification_preferences' and policyname='notification_preferences_owner_insert') then
    create policy notification_preferences_owner_insert on public.notification_preferences for insert to authenticated
      with check (exists (select 1 from public.profiles p where p.id=notification_preferences.profile_id and p.user_id=(select auth.uid()) and p.is_active=true));
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='notification_preferences' and policyname='notification_preferences_owner_update') then
    create policy notification_preferences_owner_update on public.notification_preferences for update to authenticated
      using (exists (select 1 from public.profiles p where p.id=notification_preferences.profile_id and p.user_id=(select auth.uid()) and p.is_active=true))
      with check (exists (select 1 from public.profiles p where p.id=notification_preferences.profile_id and p.user_id=(select auth.uid()) and p.is_active=true));
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='notification_preferences' and policyname='notification_preferences_owner_delete') then
    create policy notification_preferences_owner_delete on public.notification_preferences for delete to authenticated
      using (exists (select 1 from public.profiles p where p.id=notification_preferences.profile_id and p.user_id=(select auth.uid()) and p.is_active=true));
  end if;
end $$;

do $$
begin
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='notifications') then
    alter publication supabase_realtime add table public.notifications;
  end if;
end $$;
