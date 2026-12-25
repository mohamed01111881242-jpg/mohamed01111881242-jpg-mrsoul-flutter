
create type public.account_role as enum ('patient','doctor','pharmacy','courier','admin');
create type public.appointment_status as enum ('pending','confirmed','cancelled','completed');

create table public.profiles (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references auth.users(id) on delete cascade,
  full_name text not null check (char_length(full_name) between 2 and 120),
  phone text,
  role public.account_role not null default 'patient',
  area text not null default 'العبور',
  is_active boolean not null default false,
  created_at timestamptz not null default now()
);

create table public.clinics (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  address text not null,
  area text not null default 'العبور',
  is_active boolean not null default false,
  created_at timestamptz not null default now()
);

create table public.appointments (
  id uuid primary key default gen_random_uuid(),
  patient_id uuid not null references public.profiles(id),
  doctor_id uuid not null references public.profiles(id),
  clinic_id uuid not null references public.clinics(id),
  starts_at timestamptz not null,
  status public.appointment_status not null default 'pending',
  price_piasters integer not null check (price_piasters >= 0),
  created_at timestamptz not null default now(),
  constraint appointment_not_self check (patient_id <> doctor_id)
);

create index appointments_patient_time_idx on public.appointments(patient_id, starts_at);
create index appointments_doctor_time_idx on public.appointments(doctor_id, starts_at);
create index appointments_clinic_time_idx on public.appointments(clinic_id, starts_at);

create table public.delivery_settings (
  id integer primary key default 1 check (id = 1),
  price_per_km_piasters integer not null default 1000 check (price_per_km_piasters >= 0),
  courier_share_percent integer not null default 85 check (courier_share_percent between 0 and 100),
  platform_share_percent integer not null default 15 check (platform_share_percent between 0 and 100),
  courier_debt_limit_piasters integer not null default 50000 check (courier_debt_limit_piasters >= 0),
  billing_distance_source text not null default 'map' check (billing_distance_source = 'map'),
  updated_at timestamptz not null default now(),
  constraint delivery_shares_sum check (courier_share_percent + platform_share_percent = 100)
);

insert into public.delivery_settings (id) values (1) on conflict (id) do nothing;

alter table public.profiles enable row level security;
alter table public.clinics enable row level security;
alter table public.appointments enable row level security;
alter table public.delivery_settings enable row level security;

create policy "profiles_read_own" on public.profiles
for select to authenticated using (user_id = (select auth.uid()));

create policy "profiles_create_patient_self" on public.profiles
for insert to authenticated
with check (user_id = (select auth.uid()) and role = 'patient' and is_active = false);

create policy "clinics_read_active" on public.clinics
for select to authenticated using (is_active = true);

create policy "appointments_read_participant" on public.appointments
for select to authenticated using (
  patient_id in (select id from public.profiles where user_id = (select auth.uid()))
  or doctor_id in (select id from public.profiles where user_id = (select auth.uid()))
);

create policy "appointments_patient_create" on public.appointments
for insert to authenticated with check (
  status = 'pending'
  and patient_id in (
    select id from public.profiles
    where user_id = (select auth.uid()) and role = 'patient' and is_active = true
  )
);

create policy "delivery_settings_read_authenticated" on public.delivery_settings
for select to authenticated using (true);

revoke all on public.profiles, public.clinics, public.appointments, public.delivery_settings from anon;
grant select, insert on public.profiles to authenticated;
grant select on public.clinics, public.delivery_settings to authenticated;
grant select, insert on public.appointments to authenticated;
