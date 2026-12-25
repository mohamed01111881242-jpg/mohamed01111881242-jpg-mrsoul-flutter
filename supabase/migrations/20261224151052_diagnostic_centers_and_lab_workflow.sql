
create table if not exists public.diagnostic_centers (
  id uuid primary key default gen_random_uuid(),
  owner_profile_id uuid not null unique references public.profiles(id),
  name text not null check (char_length(name) between 2 and 180),
  center_type text not null default 'laboratory' check (center_type in ('laboratory','radiology','both')),
  address text not null, area text not null default 'العبور', phone text,
  latitude numeric, longitude numeric, opening_hours jsonb not null default '{}'::jsonb,
  is_verified boolean not null default false, is_active boolean not null default false,
  created_at timestamptz not null default now()
);
create table if not exists public.diagnostic_test_catalog (
  id uuid primary key default gen_random_uuid(),
  center_id uuid not null references public.diagnostic_centers(id) on delete cascade,
  code text, name_ar text not null, category text not null default 'تحاليل',
  description text, preparation_instructions text,
  price_piasters integer not null default 0 check (price_piasters >= 0),
  sample_type text, turnaround_hours integer check (turnaround_hours is null or turnaround_hours >= 0),
  is_active boolean not null default true, created_at timestamptz not null default now()
);
create table if not exists public.diagnostic_orders (
  id uuid primary key default gen_random_uuid(),
  patient_id uuid not null references public.profiles(id),
  doctor_id uuid references public.profiles(id),
  appointment_id uuid references public.appointments(id),
  center_id uuid not null references public.diagnostic_centers(id),
  order_type text not null default 'lab' check (order_type in ('lab','radiology')),
  status text not null default 'requested' check (status in ('requested','accepted','scheduled','sample_collected','in_progress','completed','cancelled','rejected')),
  scheduled_at timestamptz,
  collection_method text not null default 'center' check (collection_method in ('center','home')),
  patient_notes text, doctor_notes text,
  total_piasters integer not null default 0 check (total_piasters >= 0),
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists public.diagnostic_order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.diagnostic_orders(id) on delete cascade,
  test_id uuid references public.diagnostic_test_catalog(id),
  test_name_snapshot text not null,
  price_piasters integer not null default 0 check (price_piasters >= 0),
  item_notes text, created_at timestamptz not null default now()
);
create table if not exists public.diagnostic_results (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.diagnostic_orders(id) on delete cascade,
  uploaded_by uuid not null references public.profiles(id),
  result_file_path text, mime_type text, result_text text,
  is_final boolean not null default false, released_to_patient_at timestamptz,
  created_at timestamptz not null default now(),
  check (result_file_path is not null or result_text is not null)
);
create index if not exists diagnostic_centers_area_active_idx on public.diagnostic_centers(area,is_active);
create index if not exists diagnostic_catalog_center_active_idx on public.diagnostic_test_catalog(center_id,is_active);
create index if not exists diagnostic_orders_patient_created_idx on public.diagnostic_orders(patient_id,created_at desc);
create index if not exists diagnostic_orders_center_status_idx on public.diagnostic_orders(center_id,status,created_at desc);
create index if not exists diagnostic_results_order_idx on public.diagnostic_results(order_id,created_at desc);
alter table public.diagnostic_centers enable row level security;
alter table public.diagnostic_test_catalog enable row level security;
alter table public.diagnostic_orders enable row level security;
alter table public.diagnostic_order_items enable row level security;
alter table public.diagnostic_results enable row level security;

create policy diagnostic_centers_read_active on public.diagnostic_centers for select to authenticated
using (is_active or private.is_active_admin() or owner_profile_id in (select id from public.profiles where user_id=(select auth.uid())));
create policy diagnostic_centers_admin_manage on public.diagnostic_centers for all to authenticated
using (private.is_active_admin()) with check (private.is_active_admin());

create policy diagnostic_catalog_read_active on public.diagnostic_test_catalog for select to authenticated
using ((is_active and exists(select 1 from public.diagnostic_centers c where c.id=center_id and c.is_active)) or private.is_active_admin()
or exists(select 1 from public.diagnostic_centers c join public.profiles p on p.id=c.owner_profile_id where c.id=center_id and p.user_id=(select auth.uid())));
create policy diagnostic_catalog_center_manage on public.diagnostic_test_catalog for all to authenticated
using (private.is_active_admin() or exists(select 1 from public.diagnostic_centers c join public.profiles p on p.id=c.owner_profile_id where c.id=center_id and p.user_id=(select auth.uid()) and p.role='diagnostic_center' and p.is_active))
with check (private.is_active_admin() or exists(select 1 from public.diagnostic_centers c join public.profiles p on p.id=c.owner_profile_id where c.id=center_id and p.user_id=(select auth.uid()) and p.role='diagnostic_center' and p.is_active));

create policy diagnostic_orders_read_parties on public.diagnostic_orders for select to authenticated
using (private.is_active_admin()
or patient_id in (select id from public.profiles where user_id=(select auth.uid()))
or doctor_id in (select id from public.profiles where user_id=(select auth.uid()))
or exists(select 1 from public.diagnostic_centers c join public.profiles p on p.id=c.owner_profile_id where c.id=center_id and p.user_id=(select auth.uid())));
create policy diagnostic_orders_create_patient_or_doctor on public.diagnostic_orders for insert to authenticated
with check (patient_id in (select id from public.profiles where user_id=(select auth.uid()))
and (doctor_id is null or doctor_id in (select id from public.profiles where user_id=(select auth.uid()))));
create policy diagnostic_orders_center_update on public.diagnostic_orders for update to authenticated
using (private.is_active_admin() or exists(select 1 from public.diagnostic_centers c join public.profiles p on p.id=c.owner_profile_id where c.id=center_id and p.user_id=(select auth.uid()) and p.role='diagnostic_center' and p.is_active))
with check (private.is_active_admin() or exists(select 1 from public.diagnostic_centers c join public.profiles p on p.id=c.owner_profile_id where c.id=center_id and p.user_id=(select auth.uid()) and p.role='diagnostic_center' and p.is_active));

create policy diagnostic_items_read_parties on public.diagnostic_order_items for select to authenticated
using (exists(select 1 from public.diagnostic_orders o where o.id=order_id and (
 private.is_active_admin() or o.patient_id in (select id from public.profiles where user_id=(select auth.uid()))
 or o.doctor_id in (select id from public.profiles where user_id=(select auth.uid()))
 or exists(select 1 from public.diagnostic_centers c join public.profiles p on p.id=c.owner_profile_id where c.id=o.center_id and p.user_id=(select auth.uid())))));
create policy diagnostic_items_manage_admin_center on public.diagnostic_order_items for all to authenticated
using (private.is_active_admin() or exists(select 1 from public.diagnostic_orders o join public.diagnostic_centers c on c.id=o.center_id join public.profiles p on p.id=c.owner_profile_id where o.id=order_id and p.user_id=(select auth.uid()) and p.role='diagnostic_center' and p.is_active))
with check (private.is_active_admin() or exists(select 1 from public.diagnostic_orders o join public.diagnostic_centers c on c.id=o.center_id join public.profiles p on p.id=c.owner_profile_id where o.id=order_id and p.user_id=(select auth.uid()) and p.role='diagnostic_center' and p.is_active));

create policy diagnostic_results_read_parties on public.diagnostic_results for select to authenticated
using (exists(select 1 from public.diagnostic_orders o where o.id=order_id and (
 private.is_active_admin() or o.patient_id in (select id from public.profiles where user_id=(select auth.uid()))
 or o.doctor_id in (select id from public.profiles where user_id=(select auth.uid()))
 or exists(select 1 from public.diagnostic_centers c join public.profiles p on p.id=c.owner_profile_id where c.id=o.center_id and p.user_id=(select auth.uid())))));
create policy diagnostic_results_upload_center on public.diagnostic_results for insert to authenticated
with check (uploaded_by in (select id from public.profiles where user_id=(select auth.uid()))
and exists(select 1 from public.diagnostic_orders o join public.diagnostic_centers c on c.id=o.center_id join public.profiles p on p.id=c.owner_profile_id where o.id=order_id and p.user_id=(select auth.uid()) and p.role='diagnostic_center' and p.is_active));

grant select, insert, update, delete on public.diagnostic_centers, public.diagnostic_test_catalog, public.diagnostic_orders, public.diagnostic_order_items, public.diagnostic_results to authenticated;
