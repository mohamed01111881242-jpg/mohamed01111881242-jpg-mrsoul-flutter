
create table if not exists public.service_areas (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  city text not null default 'القاهرة',
  is_active boolean not null default false,
  created_at timestamptz not null default now()
);
create table if not exists public.facility_categories (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  name_ar text not null,
  facility_group text not null check (facility_group in ('clinic','hospital','medical_center')),
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);
create table if not exists public.medical_specialties (
  id uuid primary key default gen_random_uuid(),
  name_ar text not null unique,
  category text,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);
create table if not exists public.doctor_specialties (
  id uuid primary key default gen_random_uuid(),
  doctor_profile_id uuid not null references public.profiles(id) on delete cascade,
  specialty_id uuid not null references public.medical_specialties(id),
  is_primary boolean not null default false,
  is_active boolean not null default true,
  unique(doctor_profile_id,specialty_id)
);
alter table public.clinics
  add column if not exists facility_category_id uuid references public.facility_categories(id),
  add column if not exists latitude numeric,
  add column if not exists longitude numeric,
  add column if not exists phone text,
  add column if not exists opening_hours jsonb not null default '{}'::jsonb,
  add column if not exists description text;
alter table public.pharmacies
  add column if not exists phone text,
  add column if not exists opening_hours jsonb not null default '{}'::jsonb,
  add column if not exists delivery_available boolean not null default true;
alter table public.profiles
  add column if not exists national_id_last4 text,
  add column if not exists avatar_path text;

alter table public.service_areas enable row level security;
alter table public.facility_categories enable row level security;
alter table public.medical_specialties enable row level security;
alter table public.doctor_specialties enable row level security;

drop policy if exists service_areas_read_active_or_admin on public.service_areas;
create policy service_areas_read_active_or_admin on public.service_areas
for select to authenticated using (is_active or private.is_active_admin());
drop policy if exists service_areas_admin_manage on public.service_areas;
create policy service_areas_admin_manage on public.service_areas
for all to authenticated using (private.is_active_admin()) with check (private.is_active_admin());

drop policy if exists facility_categories_read_active_or_admin on public.facility_categories;
create policy facility_categories_read_active_or_admin on public.facility_categories
for select to authenticated using (is_active or private.is_active_admin());
drop policy if exists facility_categories_admin_manage on public.facility_categories;
create policy facility_categories_admin_manage on public.facility_categories
for all to authenticated using (private.is_active_admin()) with check (private.is_active_admin());

drop policy if exists specialties_read_active_or_admin on public.medical_specialties;
create policy specialties_read_active_or_admin on public.medical_specialties
for select to authenticated using (is_active or private.is_active_admin());
drop policy if exists specialties_admin_manage on public.medical_specialties;
create policy specialties_admin_manage on public.medical_specialties
for all to authenticated using (private.is_active_admin()) with check (private.is_active_admin());

drop policy if exists doctor_specialties_admin_manage on public.doctor_specialties;
create policy doctor_specialties_admin_manage on public.doctor_specialties
for all to authenticated using (private.is_active_admin()) with check (private.is_active_admin());

insert into public.service_areas(name,city,is_active) values
('العبور','القليوبية',true),('الشروق','القاهرة',false),('بدر','القاهرة',false),
('العبور الجديدة','القليوبية',false),('مصر الجديدة','القاهرة',false),
('مدينة نصر','القاهرة',false),('عين شمس','القاهرة',false)
on conflict(name) do nothing;

insert into public.facility_categories(code,name_ar,facility_group) values
('private_clinic','عيادة خاصة','clinic'),
('specialized_clinic','عيادة تخصصية','clinic'),
('public_hospital','مستشفى عامة','hospital'),
('private_hospital','مستشفى خاصة','hospital'),
('medical_center','مركز طبي','medical_center'),
('diagnostic_center','مركز أشعة وتحاليل','medical_center')
on conflict(code) do nothing;

insert into public.medical_specialties(name_ar,category) values
('باطنة','طب بشري'),('أطفال','طب بشري'),('نساء وتوليد','طب بشري'),('عظام','طب بشري'),
('قلب وأوعية دموية','طب بشري'),('جلدية','طب بشري'),('أنف وأذن وحنجرة','طب بشري'),
('عيون','طب بشري'),('أسنان','طب أسنان'),('مخ وأعصاب','طب بشري'),
('مسالك بولية','طب بشري'),('جراحة عامة','طب بشري'),('نفسية وعصبية','طب بشري'),
('علاج طبيعي','تأهيل'),('أشعة','تشخيص'),('تحاليل طبية','تشخيص')
on conflict(name_ar) do nothing;
