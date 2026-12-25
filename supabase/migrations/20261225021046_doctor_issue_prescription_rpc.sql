-- Doctor-authored prescription and follow-up workflow.
-- Writes are server-mediated so doctors cannot directly mutate prescription tables.
revoke insert, update, delete, truncate on table public.prescriptions, public.prescription_items
  from public, anon, authenticated;

create or replace function public.doctor_issue_prescription(
  p_appointment_id uuid,
  p_clinical_notes text,
  p_follow_up_at timestamptz,
  p_follow_up_note text,
  p_items jsonb
)
returns table(prescription_id uuid, appointment_id uuid, issued_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_doctor_id uuid;
  v_patient_id uuid;
  v_appointment_status public.appointment_status;
  v_appointment_starts_at timestamptz;
  v_prescription_id uuid;
  v_item jsonb;
  v_count integer;
begin
  select p.id into v_doctor_id
  from public.profiles p
  where p.user_id = (select auth.uid())
    and p.role = 'doctor'::public.account_role
    and p.is_active = true;

  if v_doctor_id is null then
    raise exception 'يجب تسجيل الدخول بحساب طبيب نشط.';
  end if;

  if p_appointment_id is null then
    raise exception 'الحجز غير صالح.';
  end if;

  if p_clinical_notes is not null and char_length(p_clinical_notes) > 3000 then
    raise exception 'الملاحظات الطبية أطول من الحد المسموح.';
  end if;
  if p_follow_up_note is not null and char_length(p_follow_up_note) > 1000 then
    raise exception 'ملاحظة المتابعة أطول من الحد المسموح.';
  end if;
  if p_follow_up_at is not null and p_follow_up_at <= now() then
    raise exception 'موعد المتابعة يجب أن يكون في المستقبل.';
  end if;
  if p_items is null or jsonb_typeof(p_items) <> 'array' then
    raise exception 'أضف أصناف الروشتة في صورة قائمة.';
  end if;

  select a.patient_id, a.status, a.starts_at
    into v_patient_id, v_appointment_status, v_appointment_starts_at
  from public.appointments a
  where a.id = p_appointment_id
    and a.doctor_id = v_doctor_id
  for update;

  if not found then
    raise exception 'الحجز غير موجود أو لا يتبع حسابك.';
  end if;
  if v_appointment_status not in ('confirmed'::public.appointment_status, 'completed'::public.appointment_status) then
    raise exception 'لا يمكن إصدار روشتة إلا لحجز مؤكد.';
  end if;
  if v_appointment_status='confirmed'::public.appointment_status and v_appointment_starts_at>now() then
    raise exception 'لا يمكن إصدار الروشتة قبل موعد الكشف.';
  end if;
  if exists (
    select 1 from public.prescriptions pr
    where pr.appointment_id = p_appointment_id
      
  ) then
    raise exception 'تم إصدار روشتة لهذا الحجز بالفعل.';
  end if;

  select count(*) into v_count from jsonb_array_elements(p_items);
  if v_count < 1 or v_count > 40 then
    raise exception 'يجب أن تحتوي الروشتة على صنف واحد إلى 40 صنفًا.';
  end if;

  for v_item in select value from jsonb_array_elements(p_items)
  loop
    if jsonb_typeof(v_item) <> 'object'
       or nullif(btrim(v_item->>'medicine_name'), '') is null
       or char_length(v_item->>'medicine_name') > 200 then
      raise exception 'اسم الدواء مطلوب وبحد أقصى 200 حرف.';
    end if;
    if char_length(coalesce(v_item->>'strength','')) > 120
       or char_length(coalesce(v_item->>'dosage','')) > 300
       or char_length(coalesce(v_item->>'duration','')) > 120
       or char_length(coalesce(v_item->>'quantity','')) > 80
       or char_length(coalesce(v_item->>'instructions','')) > 1000 then
      raise exception 'أحد حقول الدواء أطول من الحد المسموح.';
    end if;
  end loop;

  insert into public.prescriptions(
    appointment_id, patient_id, doctor_id, status, clinical_notes, issued_at, follow_up_at
  )
  values (
    p_appointment_id, v_patient_id, v_doctor_id, 'issued'::public.prescription_status,
    nullif(btrim(p_clinical_notes), ''), now(), p_follow_up_at
  )
  returning id into v_prescription_id;

  insert into public.prescription_items(
    prescription_id, medicine_name, strength, dosage, duration, quantity, instructions, sort_order
  )
  select
    v_prescription_id,
    btrim(x.item->>'medicine_name'),
    nullif(btrim(x.item->>'strength'), ''),
    nullif(btrim(x.item->>'dosage'), ''),
    nullif(btrim(x.item->>'duration'), ''),
    nullif(btrim(x.item->>'quantity'), ''),
    nullif(btrim(x.item->>'instructions'), ''),
    x.ordinality::integer
  from jsonb_array_elements(p_items) with ordinality as x(item, ordinality);

  update public.appointments
  set status = 'completed'::public.appointment_status,
      follow_up_at = p_follow_up_at,
      follow_up_note = nullif(btrim(p_follow_up_note), '')
  where id = p_appointment_id;

  return query
    select v_prescription_id, p_appointment_id, now();
end;
$function$;

revoke all on function public.doctor_issue_prescription(uuid, text, timestamptz, text, jsonb) from public, anon;
grant execute on function public.doctor_issue_prescription(uuid, text, timestamptz, text, jsonb) to authenticated;
