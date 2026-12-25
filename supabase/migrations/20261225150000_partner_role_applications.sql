-- Partner onboarding requests. This migration is intentionally branch-only until isolated tests pass.
create table if not exists public.role_applications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  requested_role public.account_role not null check (requested_role in ('doctor','pharmacy','courier','diagnostic_center')),
  full_name text not null check (char_length(trim(full_name)) between 2 and 120),
  contact_email text not null check (char_length(contact_email) <= 254),
  phone text not null check (char_length(trim(phone)) between 7 and 30),
  area text not null default 'العبور' check (char_length(trim(area)) between 2 and 100),
  organization_name text check (organization_name is null or char_length(organization_name) <= 160),
  facility_address text check (facility_address is null or char_length(facility_address) <= 300),
  requested_specialty_ids uuid[] not null default '{}'::uuid[],
  pharmacy_license_number text check (pharmacy_license_number is null or char_length(pharmacy_license_number) <= 120),
  professional_registration text check (professional_registration is null or char_length(professional_registration) <= 120),
  applicant_note text check (applicant_note is null or char_length(applicant_note) <= 1000),
  status text not null default 'pending' check (status in ('pending','reviewing','rejected')),
  admin_note text check (admin_note is null or char_length(admin_note) <= 1000),
  reviewed_by uuid references public.profiles(id),
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint role_application_doctor_specialty_required check (requested_role <> 'doctor' or cardinality(requested_specialty_ids) > 0),
  constraint role_application_facility_address_required check (requested_role not in ('pharmacy','diagnostic_center') or char_length(trim(coalesce(facility_address,''))) >= 8),
  constraint role_application_pharmacy_license_required check (requested_role <> 'pharmacy' or char_length(trim(coalesce(pharmacy_license_number,''))) >= 4)
);

create unique index if not exists role_applications_one_open_per_user_role
  on public.role_applications(user_id, requested_role)
  where status in ('pending','reviewing');
create index if not exists role_applications_status_created_idx
  on public.role_applications(status, created_at desc);

alter table public.role_applications enable row level security;
revoke all on public.role_applications from anon;
grant select, insert, update on public.role_applications to authenticated;

drop policy if exists role_applications_submit_own on public.role_applications;
create policy role_applications_submit_own
  on public.role_applications for insert to authenticated
  with check (
    user_id = auth.uid()
    and lower(contact_email) = lower(coalesce(auth.jwt() ->> 'email',''))
    and status = 'pending'
    and reviewed_by is null
    and reviewed_at is null
    and admin_note is null
  );

drop policy if exists role_applications_read_own_or_admin on public.role_applications;
create policy role_applications_read_own_or_admin
  on public.role_applications for select to authenticated
  using (user_id = auth.uid() or private.is_active_admin());

drop policy if exists role_applications_admin_update on public.role_applications;
create policy role_applications_admin_update
  on public.role_applications for update to authenticated
  using (private.is_active_admin())
  with check (
    private.is_active_admin()
    and reviewed_by = (select p.id from public.profiles p where p.user_id = auth.uid() and p.role = 'admin' and p.is_active = true)
  );

-- Keep applicant identity and requested role immutable after submission.
-- Admin review may change only review fields; it cannot turn an application into another person's account.
create or replace function public.guard_role_application_review_update()
returns trigger
language plpgsql
set search_path = pg_catalog, public
as $$
declare
  active_admin_profile uuid;
begin
  if new.user_id is distinct from old.user_id
    or new.requested_role is distinct from old.requested_role
    or new.full_name is distinct from old.full_name
    or new.contact_email is distinct from old.contact_email
    or new.phone is distinct from old.phone
    or new.area is distinct from old.area
    or new.organization_name is distinct from old.organization_name
    or new.facility_address is distinct from old.facility_address
    or new.requested_specialty_ids is distinct from old.requested_specialty_ids
    or new.pharmacy_license_number is distinct from old.pharmacy_license_number
    or new.professional_registration is distinct from old.professional_registration
    or new.applicant_note is distinct from old.applicant_note
    or new.created_at is distinct from old.created_at then
    raise exception 'بيانات مقدم الطلب ونوع الشراكة لا يمكن تعديلها بعد الإرسال.';
  end if;

  if old.status = 'rejected' and new.status <> 'rejected' then
    raise exception 'لا يمكن إعادة فتح طلب مرفوض من نفس شاشة المراجعة.';
  end if;

  select p.id into active_admin_profile
  from public.profiles p
  where p.user_id = auth.uid()
    and p.role = 'admin'
    and p.is_active = true;

  if active_admin_profile is null
    or new.reviewed_by is distinct from active_admin_profile
    or new.reviewed_at is null then
    raise exception 'يجب تسجيل المراجعة بهوية مدير النظام النشط.';
  end if;

  if new.status is distinct from old.status and new.status not in ('reviewing','rejected') then
    raise exception 'حالة المراجعة غير مسموح بها.';
  end if;

  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists role_applications_guard_review_update on public.role_applications;
create trigger role_applications_guard_review_update
before update on public.role_applications
for each row execute function public.guard_role_application_review_update();
revoke all on function public.guard_role_application_review_update() from public, anon, authenticated;


-- Server-written audit trail for future identity-bound partner provisioning.
-- Browser roles can read only through the active-admin policy; writes remain service-side.
create table if not exists public.partner_provisioning_events (
  id uuid primary key default gen_random_uuid(),
  application_id uuid not null references public.role_applications(id) on delete restrict,
  applicant_user_id uuid not null references auth.users(id) on delete restrict,
  actor_admin_profile_id uuid not null references public.profiles(id) on delete restrict,
  action text not null check (action in ('preflight','provision','reject','rollback')),
  outcome text not null check (outcome in ('started','succeeded','blocked','failed')),
  idempotency_key text not null unique check (char_length(idempotency_key) between 16 and 160),
  details jsonb not null default '{}'::jsonb check (pg_column_size(details) <= 16384),
  created_at timestamptz not null default now()
);

create index if not exists partner_provisioning_events_application_created_idx
  on public.partner_provisioning_events(application_id, created_at desc);

alter table public.partner_provisioning_events enable row level security;
revoke all on public.partner_provisioning_events from anon, authenticated;
grant select on public.partner_provisioning_events to authenticated;

drop policy if exists partner_provisioning_events_admin_read on public.partner_provisioning_events;
create policy partner_provisioning_events_admin_read
  on public.partner_provisioning_events for select to authenticated
  using (private.is_active_admin());

-- No INSERT/UPDATE/DELETE policy is granted to browser sessions.
-- The future Edge Function writes with the server-side service role only after validating the admin JWT.
