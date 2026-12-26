-- Reject appointments whose exact timestamp has already passed.
-- This closes the same-day gap: the slot listing already hides past slots,
-- but the booking RPC must enforce the rule independently.

create or replace function public.create_patient_appointment(
  p_doctor_clinic_id uuid,
  p_starts_at timestamp with time zone,
  p_address_snapshot jsonb default null,
  p_share_address boolean default false,
  p_share_location boolean default false,
  p_latitude numeric default null,
  p_longitude numeric default null
)
returns table(
  appointment_id uuid,
  appointment_status public.appointment_status,
  price_piasters integer
)
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_patient uuid;
  v_doctor uuid;
  v_clinic uuid;
  v_price integer;
  v_date date;
  v_time time;
  v_open time;
  v_close time;
  v_slot integer;
  v_exception text;
  v_attendance text;
  v_appointment_id uuid;
begin
  if p_share_address or p_share_location or p_address_snapshot is not null
     or p_latitude is not null or p_longitude is not null then
    raise exception 'حجز العيادة لا يحتاج عنوان المريض أو موقعه. عنوان العيادة وموقعها متاحان للمريض قبل الحجز.';
  end if;

  select id into v_patient
  from public.profiles
  where user_id = (select auth.uid())
    and role = 'patient'::public.account_role
    and is_active = true;

  if v_patient is null then
    raise exception 'يجب تسجيل الدخول بحساب مريض نشط.';
  end if;

  select dc.doctor_id, dc.clinic_id, dc.consultation_price_piasters
    into v_doctor, v_clinic, v_price
  from public.doctor_clinics dc
  join public.clinics c on c.id = dc.clinic_id
  join public.profiles d on d.id = dc.doctor_id
  join public.service_areas sa on sa.name = c.area
  where dc.id = p_doctor_clinic_id
    and dc.is_active
    and c.is_active
    and d.is_active
    and d.role = 'doctor'::public.account_role
    and sa.is_active
    and sa.booking_enabled;

  if v_doctor is null then
    raise exception 'الطبيب أو العيادة غير متاحين للحجز.';
  end if;

  v_date := (p_starts_at at time zone 'Africa/Cairo')::date;
  v_time := (p_starts_at at time zone 'Africa/Cairo')::time;

  if v_date < (now() at time zone 'Africa/Cairo')::date then
    raise exception 'تاريخ الموعد سابق.';
  end if;

  -- Compare absolute timestamptz values; this also rejects a past time today.
  if p_starts_at <= now() then
    raise exception 'وقت الموعد يجب أن يكون في المستقبل.';
  end if;

  select status into v_attendance
  from public.doctor_attendance_confirmations
  where doctor_clinic_id = p_doctor_clinic_id
    and session_date = v_date;

  if v_attendance is distinct from 'ready' then
    raise exception 'الطبيب لم يؤكد حضوره في هذا اليوم بعد.';
  end if;

  select exception_type, opens_at, closes_at
    into v_exception, v_open, v_close
  from public.doctor_schedule_exceptions
  where doctor_clinic_id = p_doctor_clinic_id
    and exception_date = v_date;

  if v_exception = 'closed' then
    raise exception 'العيادة مغلقة في هذا اليوم.';
  end if;

  if v_exception = 'modified' then
    select slot_minutes into v_slot
    from public.doctor_weekly_schedules
    where doctor_clinic_id = p_doctor_clinic_id
      and day_of_week = extract(dow from v_date)::int
      and is_active;
  else
    select opens_at, closes_at, slot_minutes
      into v_open, v_close, v_slot
    from public.doctor_weekly_schedules
    where doctor_clinic_id = p_doctor_clinic_id
      and day_of_week = extract(dow from v_date)::int
      and is_active;
  end if;

  if v_open is null or v_close is null or v_slot is null
     or v_time < v_open or v_time >= v_close then
    raise exception 'الموعد خارج ساعات عمل الطبيب.';
  end if;

  if mod(extract(epoch from (v_time - v_open))::integer, v_slot * 60) <> 0 then
    raise exception 'الموعد ليس ضمن مواعيد الحجز المتاحة.';
  end if;

  if exists (
    select 1 from public.appointments a
    where a.doctor_id = v_doctor
      and a.starts_at = p_starts_at
      and a.status in ('pending', 'confirmed')
  ) then
    raise exception 'هذا الموعد تم حجزه بالفعل. اختر موعدًا آخر.';
  end if;

  insert into public.appointments(
    patient_id, doctor_id, clinic_id, starts_at, status, price_piasters,
    patient_address_snapshot, patient_address_shared,
    patient_location_latitude, patient_location_longitude,
    patient_location_shared, patient_location_shared_at
  )
  values (
    v_patient, v_doctor, v_clinic, p_starts_at, 'pending', v_price,
    null, false, null, null, false, null
  )
  returning id into v_appointment_id;

  insert into public.notifications(
    recipient_profile_id, event_type, title, message, related_type, related_id
  )
  values (
    v_doctor, 'appointment_requested', 'طلب حجز جديد',
    'لديك طلب حجز جديد يحتاج إلى التأكيد.', 'appointment', v_appointment_id
  );

  return query
  select v_appointment_id, 'pending'::public.appointment_status, v_price;

exception
  when unique_violation then
    raise exception 'هذا الموعد تم حجزه للتو. اختر موعدًا آخر.';
end;
$function$;
