-- Disposable PostgreSQL harness for partner-onboarding migrations only.
create extension if not exists pgcrypto;
create role anon nologin;
create role authenticated nologin;
create role service_role nologin bypassrls;
create schema auth;
create schema private;
create type public.account_role as enum ('patient','doctor','pharmacy','courier','diagnostic_center','support_agent','admin');
create table auth.users (id uuid primary key, email text not null);
create table public.profiles (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null unique references auth.users(id),
 full_name text not null,
 phone text,
 role public.account_role not null,
 area text not null default 'العبور',
 is_active boolean not null default false,
 courier_kind text not null default 'platform'
);
create table public.pharmacies (
 id uuid primary key default gen_random_uuid(),
 profile_id uuid not null,
 name text not null,
 address text not null,
 area text not null default 'العبور',
 phone text,
 license_number text,
 delivery_available boolean not null default true,
 is_active boolean not null default false,
 is_verified boolean not null default false
);
create table public.medical_specialties (
 id uuid primary key,
 is_active boolean not null default true
);
create table public.doctor_specialties (
 id uuid primary key default gen_random_uuid(),
 doctor_profile_id uuid not null references public.profiles(id),
 specialty_id uuid not null references public.medical_specialties(id),
 is_primary boolean not null default false,
 is_active boolean not null default true
);
create table public.diagnostic_centers (
 id uuid primary key default gen_random_uuid(),
 owner_profile_id uuid not null references public.profiles(id),
 name text not null,
 center_type text not null,
 address text not null,
 area text not null,
 phone text,
 license_number text,
 is_verified boolean not null default false,
 is_active boolean not null default false
);
create table public.pharmacy_couriers (
 id uuid primary key default gen_random_uuid(),
 profile_id uuid not null unique references public.profiles(id),
 pharmacy_id uuid not null references public.pharmacies(id),
 created_by uuid references public.profiles(id)
);

-- Minimal pre-existing delivery settings table/policies for the visibility migration test.
create table public.delivery_settings (
 id integer primary key,
 billing_distance_source text not null default 'map',
 courier_debt_limit_piasters bigint not null default 0,
 courier_share_percent numeric not null default 50,
 platform_share_percent numeric not null default 50,
 gps_difference_threshold_meters integer not null default 0,
 min_delivery_fee_piasters bigint not null default 0,
 max_delivery_fee_piasters bigint not null default 0,
 price_per_km_piasters bigint not null default 0,
 pharmacy_fulfillment_mode text not null default 'sequential'
);
alter table public.delivery_settings enable row level security;

create function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $$;
create function auth.jwt() returns jsonb language sql stable as $$ select coalesce(nullif(current_setting('request.jwt.claims',true),''),'{}')::jsonb $$;
create function auth.role() returns text language sql stable as $$ select coalesce(auth.jwt()->>'role','') $$;
create function private.is_active_admin() returns boolean language sql stable security definer set search_path=pg_catalog,public as $body$ select exists(select 1 from public.profiles p where p.user_id=auth.uid() and p.role='admin' and p.is_active) $body$;

create policy delivery_settings_admin_only on public.delivery_settings
 for all to authenticated using (private.is_active_admin()) with check (private.is_active_admin());
create policy delivery_settings_read_authenticated on public.delivery_settings
 for select to authenticated using (true);
create policy delivery_settings_admin_update on public.delivery_settings
 for update to authenticated using (private.is_active_admin()) with check (private.is_active_admin());
alter default privileges in schema public grant all on tables to service_role;
alter default privileges in schema public grant all on sequences to service_role;
grant usage on schema public,auth,private to authenticated,service_role;
grant execute on function auth.uid(),auth.jwt(),auth.role(),private.is_active_admin() to authenticated,service_role;
grant usage on type public.account_role to authenticated,service_role;
grant select,insert,update on auth.users,public.profiles,public.pharmacies,public.medical_specialties to authenticated,service_role;
