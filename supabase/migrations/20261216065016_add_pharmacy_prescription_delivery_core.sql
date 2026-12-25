
create type public.prescription_status as enum ('draft','issued','cancelled');
create type public.pharmacy_order_status as enum ('awaiting_quotes','quoted','awaiting_patient_approval','approved','preparing','ready','picked_up','delivered','cancelled');
create type public.delivery_status as enum ('unassigned','assigned','in_progress','delivered','failed','cancelled');
create type public.ledger_entry_type as enum ('delivery_share','platform_fee','debt_payment','adjustment');

create table public.doctor_clinics (
  id uuid primary key default gen_random_uuid(),
  doctor_id uuid not null references public.profiles(id) on delete restrict,
  clinic_id uuid not null references public.clinics(id) on delete restrict,
  consultation_price_piasters integer not null check (consultation_price_piasters >= 0),
  is_active boolean not null default false,
  unique (doctor_id, clinic_id)
);

create table public.pharmacies (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid not null unique references public.profiles(id) on delete restrict,
  name text not null check (char_length(name) between 2 and 160),
  address text not null,
  area text not null default 'العبور',
  latitude numeric(9,6),
  longitude numeric(9,6),
  license_number text,
  is_verified boolean not null default false,
  is_active boolean not null default false,
  created_at timestamptz not null default now(),
  check ((latitude is null and longitude is null) or (latitude between -90 and 90 and longitude between -180 and 180))
);

create table public.prescriptions (
  id uuid primary key default gen_random_uuid(),
  appointment_id uuid not null unique references public.appointments(id) on delete restrict,
  patient_id uuid not null references public.profiles(id) on delete restrict,
  doctor_id uuid not null references public.profiles(id) on delete restrict,
  status public.prescription_status not null default 'draft',
  clinical_notes text,
  issued_at timestamptz,
  follow_up_at timestamptz,
  created_at timestamptz not null default now(),
  check (follow_up_at is null or follow_up_at > created_at),
  check ((status <> 'issued') or issued_at is not null)
);

create table public.prescription_items (
  id uuid primary key default gen_random_uuid(),
  prescription_id uuid not null references public.prescriptions(id) on delete cascade,
  medicine_name text not null check (char_length(medicine_name) between 1 and 200),
  strength text,
  dosage text not null,
  duration text,
  quantity text,
  instructions text,
  sort_order integer not null default 0
);

create table public.pharmacy_orders (
  id uuid primary key default gen_random_uuid(),
  prescription_id uuid not null references public.prescriptions(id) on delete restrict,
  patient_id uuid not null references public.profiles(id) on delete restrict,
  status public.pharmacy_order_status not null default 'awaiting_quotes',
  delivery_address text not null,
  delivery_area text not null default 'العبور',
  patient_approved_at timestamptz,
  items_subtotal_piasters integer not null default 0 check (items_subtotal_piasters >= 0),
  delivery_fee_piasters integer not null default 0 check (delivery_fee_piasters >= 0),
  total_piasters integer not null default 0 check (total_piasters >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.pharmacy_quotes (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.pharmacy_orders(id) on delete restrict,
  pharmacy_id uuid not null references public.pharmacies(id) on delete restrict,
  status text not null default 'pending' check (status in ('pending','submitted','accepted','rejected','expired')),
  items_subtotal_piasters integer not null default 0 check (items_subtotal_piasters >= 0),
  estimated_ready_at timestamptz,
  valid_until timestamptz,
  submitted_at timestamptz,
  unique(order_id, pharmacy_id)
);

create table public.pharmacy_quote_items (
  id uuid primary key default gen_random_uuid(),
  quote_id uuid not null references public.pharmacy_quotes(id) on delete cascade,
  prescription_item_id uuid not null references public.prescription_items(id) on delete restrict,
  available boolean not null default false,
  offered_medicine_name text,
  offered_strength text,
  quantity text,
  unit_price_piasters integer check (unit_price_piasters is null or unit_price_piasters >= 0),
  substitution_requested boolean not null default false,
  pharmacist_note text,
  check (not substitution_requested or (offered_medicine_name is not null and pharmacist_note is not null))
);

create table public.delivery_jobs (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null unique references public.pharmacy_orders(id) on delete restrict,
  courier_profile_id uuid references public.profiles(id) on delete restrict,
  status public.delivery_status not null default 'unassigned',
  billing_distance_km numeric(8,2) not null check (billing_distance_km >= 0),
  gps_distance_km numeric(8,2) check (gps_distance_km is null or gps_distance_km >= 0),
  rate_per_km_piasters integer not null check (rate_per_km_piasters >= 0),
  courier_share_percent integer not null check (courier_share_percent between 0 and 100),
  platform_share_percent integer not null check (platform_share_percent between 0 and 100),
  delivery_fee_piasters integer not null check (delivery_fee_piasters >= 0),
  courier_share_piasters integer not null check (courier_share_piasters >= 0),
  platform_share_piasters integer not null check (platform_share_piasters >= 0),
  cash_collected boolean not null default false,
  assigned_at timestamptz,
  delivered_at timestamptz,
  created_at timestamptz not null default now(),
  check (courier_share_percent + platform_share_percent = 100),
  check (courier_share_piasters + platform_share_piasters = delivery_fee_piasters)
);

create table public.delivery_stops (
  id uuid primary key default gen_random_uuid(),
  delivery_job_id uuid not null references public.delivery_jobs(id) on delete cascade,
  pharmacy_id uuid references public.pharmacies(id) on delete restrict,
  stop_order integer not null check (stop_order > 0),
  address_snapshot text not null,
  latitude numeric(9,6),
  longitude numeric(9,6),
  picked_up_at timestamptz,
  unique(delivery_job_id, stop_order),
  check ((latitude is null and longitude is null) or (latitude between -90 and 90 and longitude between -180 and 180))
);

create table public.courier_ledger (
  id uuid primary key default gen_random_uuid(),
  courier_profile_id uuid not null references public.profiles(id) on delete restrict,
  delivery_job_id uuid references public.delivery_jobs(id) on delete restrict,
  entry_type public.ledger_entry_type not null,
  amount_piasters integer not null check (amount_piasters <> 0),
  note text,
  created_by uuid references auth.users(id) on delete restrict,
  created_at timestamptz not null default now()
);

create table public.courier_debt_payments (
  id uuid primary key default gen_random_uuid(),
  courier_profile_id uuid not null references public.profiles(id) on delete restrict,
  amount_piasters integer not null check (amount_piasters > 0),
  received_by uuid references auth.users(id) on delete restrict,
  reference text,
  created_at timestamptz not null default now()
);

create index doctor_clinics_clinic_idx on public.doctor_clinics(clinic_id);
create index prescriptions_patient_idx on public.prescriptions(patient_id, created_at desc);
create index prescription_items_prescription_idx on public.prescription_items(prescription_id);
create index pharmacy_orders_patient_idx on public.pharmacy_orders(patient_id, created_at desc);
create index pharmacy_quotes_order_idx on public.pharmacy_quotes(order_id);
create index pharmacy_quote_items_quote_idx on public.pharmacy_quote_items(quote_id);
create index delivery_jobs_courier_status_idx on public.delivery_jobs(courier_profile_id, status);
create index delivery_stops_job_order_idx on public.delivery_stops(delivery_job_id, stop_order);
create index courier_ledger_courier_time_idx on public.courier_ledger(courier_profile_id, created_at desc);
create index courier_debt_payments_courier_idx on public.courier_debt_payments(courier_profile_id, created_at desc);

alter table public.doctor_clinics enable row level security;
alter table public.pharmacies enable row level security;
alter table public.prescriptions enable row level security;
alter table public.prescription_items enable row level security;
alter table public.pharmacy_orders enable row level security;
alter table public.pharmacy_quotes enable row level security;
alter table public.pharmacy_quote_items enable row level security;
alter table public.delivery_jobs enable row level security;
alter table public.delivery_stops enable row level security;
alter table public.courier_ledger enable row level security;
alter table public.courier_debt_payments enable row level security;

create policy doctor_clinics_read_active on public.doctor_clinics for select to authenticated using (is_active = true);
create policy pharmacies_read_verified on public.pharmacies for select to authenticated using (is_active = true and is_verified = true);

create policy prescriptions_read_parties on public.prescriptions for select to authenticated using (
  patient_id in (select id from public.profiles where user_id = (select auth.uid()))
  or doctor_id in (select id from public.profiles where user_id = (select auth.uid()))
);
create policy prescription_items_read_parties on public.prescription_items for select to authenticated using (
  exists (select 1 from public.prescriptions p where p.id = prescription_id and (
    p.patient_id in (select id from public.profiles where user_id = (select auth.uid()))
    or p.doctor_id in (select id from public.profiles where user_id = (select auth.uid()))
  ))
);
create policy pharmacy_orders_read_patient on public.pharmacy_orders for select to authenticated using (
  patient_id in (select id from public.profiles where user_id = (select auth.uid()))
);
create policy pharmacy_quotes_read_order_patient_or_pharmacy on public.pharmacy_quotes for select to authenticated using (
  exists (select 1 from public.pharmacy_orders o where o.id = order_id and o.patient_id in (select id from public.profiles where user_id = (select auth.uid())))
  or exists (select 1 from public.pharmacies ph join public.profiles p on p.id=ph.profile_id where ph.id=pharmacy_id and p.user_id=(select auth.uid()))
);
create policy pharmacy_quote_items_read_related on public.pharmacy_quote_items for select to authenticated using (
  exists (
    select 1 from public.pharmacy_quotes q
    join public.pharmacy_orders o on o.id=q.order_id
    join public.pharmacies ph on ph.id=q.pharmacy_id
    join public.profiles pp on pp.id=ph.profile_id
    where q.id=quote_id and (
      o.patient_id in (select id from public.profiles where user_id=(select auth.uid()))
      or pp.user_id=(select auth.uid())
    )
  )
);
create policy delivery_jobs_read_parties on public.delivery_jobs for select to authenticated using (
  exists (select 1 from public.pharmacy_orders o where o.id=order_id and o.patient_id in (select id from public.profiles where user_id=(select auth.uid())))
  or courier_profile_id in (select id from public.profiles where user_id=(select auth.uid()))
);
create policy delivery_stops_read_related on public.delivery_stops for select to authenticated using (
  exists (select 1 from public.delivery_jobs j join public.pharmacy_orders o on o.id=j.order_id where j.id=delivery_job_id and (
    o.patient_id in (select id from public.profiles where user_id=(select auth.uid()))
    or j.courier_profile_id in (select id from public.profiles where user_id=(select auth.uid()))
  ))
);
create policy courier_ledger_read_owner on public.courier_ledger for select to authenticated using (
  courier_profile_id in (select id from public.profiles where user_id=(select auth.uid()))
);
create policy courier_debt_payments_read_owner on public.courier_debt_payments for select to authenticated using (
  courier_profile_id in (select id from public.profiles where user_id=(select auth.uid()))
);
