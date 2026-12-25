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
  professional_registration text check (professional_registration is null or char_length(professional_registration) <= 120),
  applicant_note text check (applicant_note is null or char_length(applicant_note) <= 1000),
  status text not null default 'pending' check (status in ('pending','reviewing','rejected','provisioned')),
  admin_note text check (admin_note is null or char_length(admin_note) <= 1000),
  reviewed_by uuid references public.profiles(id),
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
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
