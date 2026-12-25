-- Stronger facility identity requirements before approval/provisioning.
alter table public.role_applications
  add column if not exists facility_type text,
  add column if not exists facility_license_number text;

alter table public.role_applications
  drop constraint if exists role_application_facility_identity_check;
alter table public.role_applications
  add constraint role_application_facility_identity_check
  check (
    requested_role not in ('pharmacy','diagnostic_center')
    or char_length(trim(coalesce(organization_name,''))) >= 2
  );

alter table public.role_applications
  drop constraint if exists role_application_diagnostic_license_check;
alter table public.role_applications
  add constraint role_application_diagnostic_license_check
  check (
    requested_role <> 'diagnostic_center'
    or (
      facility_type in ('laboratory','radiology','both')
      and char_length(trim(coalesce(facility_license_number,''))) >= 4
    )
  );

create index if not exists role_applications_facility_license_idx
  on public.role_applications(lower(trim(facility_license_number)))
  where requested_role = 'diagnostic_center' and facility_license_number is not null;

-- Normalize pharmacy license values so spacing/case variants cannot create duplicates.
-- This intentionally fails closed if existing pharmacy records contain normalized duplicates.
create unique index if not exists pharmacies_license_normalized_uidx
  on public.pharmacies (lower(regexp_replace(btrim(license_number), '\s+', '', 'g')))
  where license_number is not null and btrim(license_number) <> '';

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
    or new.facility_type is distinct from old.facility_type
    or new.facility_license_number is distinct from old.facility_license_number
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
  if active_admin_profile is null or new.reviewed_by is distinct from active_admin_profile or new.reviewed_at is null then
    raise exception 'يجب تسجيل القرار بهوية مدير النظام النشط.';
  end if;

  if new.requested_role <> 'courier' and (new.courier_kind is not null or new.assigned_pharmacy_id is not null) then
    raise exception 'تعيين المندوب متاح لطلبات المندوب فقط.';
  end if;
  if old.status in ('approved','provisioned')
    and (new.courier_kind is distinct from old.courier_kind
      or new.assigned_pharmacy_id is distinct from old.assigned_pharmacy_id) then
    raise exception 'لا يمكن تغيير نوع المندوب أو الصيدلية بعد الموافقة.';
  end if;

  -- Courier details are optional while the application is pending/reviewing.
  -- They become mandatory only at the approval boundary.
  if new.requested_role = 'courier' and new.status in ('approved','provisioned') then
    if new.courier_kind is null or new.courier_kind not in ('platform','pharmacy') then raise exception 'اختر نوع المندوب قبل الموافقة.'; end if;
    if new.courier_kind = 'platform' and new.assigned_pharmacy_id is not null then raise exception 'مندوب المنصة لا يرتبط بصيدلية.'; end if;
    if new.courier_kind = 'pharmacy' then
      select exists(select 1 from public.pharmacies ph where ph.id = new.assigned_pharmacy_id and ph.is_active and ph.is_verified and ph.delivery_available)
      into pharmacy_is_eligible;
      if not pharmacy_is_eligible then raise exception 'اختر صيدلية نشطة وموثقة ومفعّل لديها التوصيل.'; end if;
    end if;
  end if;
  new.updated_at := now();
  return new;
end;
$$;
drop trigger if exists role_applications_guard_review_update on public.role_applications;
create trigger role_applications_guard_review_update before update on public.role_applications
for each row execute function public.guard_role_application_review_update();
revoke all on function public.guard_role_application_review_update() from public, anon, authenticated;
