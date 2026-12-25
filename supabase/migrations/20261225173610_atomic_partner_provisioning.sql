-- Atomic, identity-bound partner provisioning. Branch-only until isolated CI passes.
-- Auth identities are created by the applicant during onboarding; this function never invites or duplicates Auth users.

alter table public.diagnostic_centers
  add column if not exists license_number text;

create unique index if not exists diagnostic_centers_license_normalized_uidx
  on public.diagnostic_centers (lower(regexp_replace(btrim(license_number), '\s+', '', 'g')))
  where license_number is not null and btrim(license_number) <> '';

create or replace function public.provision_approved_partner(
  p_application_id uuid,
  p_admin_profile_id uuid,
  p_idempotency_key text
)
returns jsonb
language plpgsql
security definer
set search_path = pg_catalog, public, auth
as $$
declare
  app public.role_applications%rowtype;
  admin_profile public.profiles%rowtype;
  auth_email text;
  new_profile public.profiles%rowtype;
  new_pharmacy_id uuid;
  existing_profile public.profiles%rowtype;
  normalized_license text;
begin
  if p_application_id is null
    or p_admin_profile_id is null
    or p_idempotency_key is null
    or char_length(p_idempotency_key) < 16
    or char_length(p_idempotency_key) > 160 then
    raise exception 'بيانات تنفيذ الطلب غير صحيحة.';
  end if;

  select * into admin_profile
  from public.profiles
  where id = p_admin_profile_id and role = 'admin' and is_active = true;
  if not found then raise exception 'حساب الإدارة غير نشط.'; end if;

  select * into app
  from public.role_applications
  where id = p_application_id
  for update;
  if not found then raise exception 'طلب الشراكة غير موجود.'; end if;

  if app.status = 'provisioned' then
    select * into existing_profile from public.profiles where user_id = app.user_id;
    if not found then raise exception 'حالة الطلب مكتملة لكن ملف المستخدم غير موجود؛ يلزم تدخل فني.'; end if;
    return jsonb_build_object('status','already_provisioned','application_id',app.id,'profile_id',existing_profile.id,'role',existing_profile.role);
  end if;

  if app.status <> 'approved' then raise exception 'يجب اعتماد الطلب قبل إنشاء الحساب.'; end if;

  select lower(email) into auth_email from auth.users where id = app.user_id;
  if auth_email is null or auth_email <> lower(app.contact_email) then
    raise exception 'هوية Auth غير موجودة أو البريد لا يطابق الطلب.';
  end if;

  if exists(select 1 from public.profiles where user_id = app.user_id) then
    raise exception 'يوجد ملف مستخدم مرتبط مسبقاً؛ تم إيقاف الإنشاء لمنع التكرار أو تغيير الدور.';
  end if;

  if app.requested_role = 'doctor' then
    if cardinality(app.requested_specialty_ids) = 0
      or exists (
        select 1 from unnest(app.requested_specialty_ids) sid
        left join public.medical_specialties ms on ms.id = sid and ms.is_active
        where ms.id is null
      ) then raise exception 'تخصصات الطبيب ناقصة أو غير نشطة.'; end if;
  elsif app.requested_role = 'pharmacy' then
    if length(trim(coalesce(app.organization_name,''))) < 2
      or length(trim(coalesce(app.facility_address,''))) < 8
      or length(trim(coalesce(app.pharmacy_license_number,''))) < 4 then
      raise exception 'بيانات الصيدلية غير مكتملة.'; end if;
    normalized_license := lower(regexp_replace(btrim(app.pharmacy_license_number), '\s+', '', 'g'));
    if exists(select 1 from public.pharmacies where lower(regexp_replace(btrim(license_number), '\s+', '', 'g')) = normalized_license) then
      raise exception 'رقم ترخيص الصيدلية مستخدم بالفعل.'; end if;
  elsif app.requested_role = 'diagnostic_center' then
    if length(trim(coalesce(app.organization_name,''))) < 2
      or length(trim(coalesce(app.facility_address,''))) < 8
      or app.facility_type not in ('laboratory','radiology','both')
      or length(trim(coalesce(app.facility_license_number,''))) < 4 then
      raise exception 'بيانات مركز التشخيص غير مكتملة.'; end if;
    normalized_license := lower(regexp_replace(btrim(app.facility_license_number), '\s+', '', 'g'));
    if exists(select 1 from public.diagnostic_centers where lower(regexp_replace(btrim(license_number), '\s+', '', 'g')) = normalized_license) then
      raise exception 'رقم ترخيص مركز التشخيص مستخدم بالفعل.'; end if;
  elsif app.requested_role = 'courier' then
    if app.courier_kind not in ('platform','pharmacy') then raise exception 'نوع المندوب غير محدد.'; end if;
    if app.courier_kind = 'platform' and app.assigned_pharmacy_id is not null then
      raise exception 'مندوب المنصة لا يرتبط بصيدلية.'; end if;
    if app.courier_kind = 'pharmacy' and not exists(
      select 1 from public.pharmacies where id = app.assigned_pharmacy_id and is_active and is_verified and delivery_available
    ) then raise exception 'الصيدلية المرتبط بها المندوب غير نشطة أو غير موثقة.'; end if;
  else
    raise exception 'نوع الشراكة غير مدعوم.';
  end if;

  insert into public.profiles(user_id,full_name,phone,role,area,is_active,courier_kind)
  values(app.user_id,app.full_name,app.phone,app.requested_role,app.area,false,
    case when app.requested_role='courier' then app.courier_kind else 'platform' end)
  returning * into new_profile;

  if app.requested_role = 'doctor' then
    insert into public.doctor_specialties(doctor_profile_id,specialty_id,is_primary,is_active)
    select new_profile.id, sid, ord = 1, true
    from unnest(app.requested_specialty_ids) with ordinality as s(sid, ord)
    order by ord;
  elsif app.requested_role = 'pharmacy' then
    insert into public.pharmacies(profile_id,name,address,area,license_number,is_verified,is_active,phone,delivery_available)
    values(new_profile.id,trim(app.organization_name),trim(app.facility_address),app.area,
      trim(app.pharmacy_license_number),false,false,app.phone,false)
    returning id into new_pharmacy_id;
  elsif app.requested_role = 'diagnostic_center' then
    insert into public.diagnostic_centers(owner_profile_id,name,center_type,address,area,phone,license_number,is_verified,is_active)
    values(new_profile.id,trim(app.organization_name),app.facility_type,trim(app.facility_address),app.area,app.phone,
      trim(app.facility_license_number),false,false);
  elsif app.requested_role = 'courier' and app.courier_kind = 'pharmacy' then
    insert into public.pharmacy_couriers(profile_id,pharmacy_id,created_by)
    values(new_profile.id,app.assigned_pharmacy_id,p_admin_profile_id);
  end if;

  insert into public.partner_provisioning_events(
    application_id,applicant_user_id,actor_admin_profile_id,action,outcome,idempotency_key,details
  ) values (
    app.id,app.user_id,p_admin_profile_id,'provision','succeeded',p_idempotency_key,
    jsonb_build_object('role',app.requested_role,'profile_id',new_profile.id,'facility_id',new_pharmacy_id)
  );

  update public.role_applications
  set status='provisioned', updated_at=now()
  where id=app.id;

  return jsonb_build_object('status','provisioned','application_id',app.id,'profile_id',new_profile.id,
    'role',new_profile.role,'facility_id',new_pharmacy_id,'is_active',false);
end;
$$;

revoke all on function public.provision_approved_partner(uuid,uuid,text) from public, anon, authenticated;
grant execute on function public.provision_approved_partner(uuid,uuid,text) to service_role;
