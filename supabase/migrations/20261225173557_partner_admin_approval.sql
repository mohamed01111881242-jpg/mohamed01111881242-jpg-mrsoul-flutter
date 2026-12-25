-- Explicit admin approval and courier assignment metadata. Branch-only; test in disposable DB first.
alter table public.role_applications
  add column if not exists courier_kind text,
  add column if not exists assigned_pharmacy_id uuid references public.pharmacies(id) on delete restrict;

alter table public.role_applications
  drop constraint if exists role_applications_status_check;
alter table public.role_applications
  add constraint role_applications_status_check
  check (status in ('pending','reviewing','approved','rejected','provisioned'));

alter table public.role_applications
  drop constraint if exists role_application_courier_assignment_check;
alter table public.role_applications
  add constraint role_application_courier_assignment_check
  check (
    requested_role <> 'courier'
    or (
      (courier_kind is null and assigned_pharmacy_id is null)
      or (courier_kind = 'platform' and assigned_pharmacy_id is null)
      or (courier_kind = 'pharmacy' and assigned_pharmacy_id is not null)
    )
  );

drop index if exists public.role_applications_one_open_per_user_role;
create unique index role_applications_one_open_per_user_role
  on public.role_applications(user_id, requested_role)
  where status in ('pending','reviewing','approved','provisioned');

-- Applicant cannot submit admin decisions or pharmacy assignments.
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
    and courier_kind is null
    and assigned_pharmacy_id is null
  );

create or replace function public.guard_role_application_review_update()
returns trigger
language plpgsql
set search_path = pg_catalog, public
as $$
declare
  active_admin_profile uuid;
  pharmacy_is_eligible boolean := false;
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
    raise exception 'بيانات مقدم الطلب لا يمكن تعديلها بعد الإرسال.';
  end if;

  if old.status in ('rejected','provisioned') and new.status is distinct from old.status then
    raise exception 'لا يمكن إعادة فتح طلب مرفوض أو مكتمل.';
  end if;

  if old.status = 'pending' and new.status not in ('pending','reviewing','rejected') then
    raise exception 'يجب نقل الطلب إلى المراجعة قبل الموافقة.';
  end if;
  if old.status = 'reviewing' and new.status not in ('reviewing','approved','rejected') then
    raise exception 'انتقال الحالة غير مسموح.';
  end if;
  if old.status = 'approved' and new.status not in ('approved','provisioned') then
    raise exception 'الطلب الموافق عليه لا يعود إلى المراجعة.';
  end if;

  select p.id into active_admin_profile
  from public.profiles p
  where p.user_id = auth.uid() and p.role = 'admin' and p.is_active = true;

  if active_admin_profile is null
    or new.reviewed_by is distinct from active_admin_profile
    or new.reviewed_at is null then
    raise exception 'يجب تسجيل القرار بهوية مدير النظام النشط.';
  end if;

  if new.requested_role <> 'courier'
    and (new.courier_kind is not null or new.assigned_pharmacy_id is not null) then
    raise exception 'تعيين نوع المندوب والصيدلية متاح لطلبات المندوب فقط.';
  end if;

  if new.requested_role = 'courier' then
    if new.courier_kind not in ('platform','pharmacy') then
      raise exception 'اختر نوع المندوب قبل الموافقة.';
    end if;
    if new.courier_kind = 'platform' and new.assigned_pharmacy_id is not null then
      raise exception 'مندوب المنصة لا يرتبط بصيدلية.';
    end if;
    if new.courier_kind = 'pharmacy' then
      select exists(
        select 1 from public.pharmacies ph
        where ph.id = new.assigned_pharmacy_id
          and ph.is_active = true and ph.is_verified = true
      ) into pharmacy_is_eligible;
      if not pharmacy_is_eligible then
        raise exception 'يجب اختيار صيدلية نشطة وموثقة لمندوب الصيدلية.';
      end if;
    end if;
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

-- Extend audit vocabulary for the explicit human approval decision.
alter table public.partner_provisioning_events
  drop constraint if exists partner_provisioning_events_action_check;
alter table public.partner_provisioning_events
  add constraint partner_provisioning_events_action_check
  check (action in ('preflight','approve','provision','reject','rollback'));
