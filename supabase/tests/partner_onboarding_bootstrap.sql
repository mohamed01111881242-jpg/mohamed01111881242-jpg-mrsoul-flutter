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
 role public.account_role not null,
 is_active boolean not null default false
);
create table public.pharmacies (
 id uuid primary key default gen_random_uuid(),
 license_number text,
 is_active boolean not null default false,
 is_verified boolean not null default false
);
create function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $$;
create function auth.jwt() returns jsonb language sql stable as $$ select coalesce(nullif(current_setting('request.jwt.claims',true),''),'{}')::jsonb $$;
create function auth.role() returns text language sql stable as $$ select coalesce(auth.jwt()->>'role','') $$;
create function private.is_active_admin() returns boolean language sql stable security definer set search_path=pg_catalog,public as $$ select exists(select 1 from public.profiles p where p.user_id=auth.uid() and p.role='admin' and p.is_active) $$;
alter default privileges in schema public grant all on tables to service_role;
alter default privileges in schema public grant all on sequences to service_role;
grant usage on schema public,auth,private to authenticated,service_role;
grant execute on function auth.uid(),auth.jwt(),auth.role(),private.is_active_admin() to authenticated,service_role;
grant usage on type public.account_role to authenticated,service_role;
grant select,insert,update on auth.users,public.profiles,public.pharmacies to authenticated,service_role;
