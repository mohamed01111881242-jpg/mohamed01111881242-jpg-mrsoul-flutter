-- Patient case-difficulty capture, appointment completion, and doctor reviews.
alter table public.appointments
  add column if not exists case_difficulty text not null default 'moderate';
grant select(case_difficulty) on public.appointments to authenticated;

alter table public.appointments
  drop constraint if exists appointments_case_difficulty_check,
  add constraint appointments_case_difficulty_check
    check (case_difficulty in ('simple','moderate','difficult'));

create or replace function public.create_patient_appointment_with_difficulty(
  p_doctor_clinic_id uuid,
  p_starts_at timestamptz,
  p_address_snapshot jsonb default null,
  p_share_address boolean default false,
  p_share_location boolean default false,
  p_latitude numeric default null,
  p_longitude numeric default null,
  p_case_difficulty text default 'moderate'
)
returns table(appointment_id uuid,appointment_status public.appointment_status,price_piasters integer)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_patient_id uuid;
  v_booking record;
begin
  if p_case_difficulty not in ('simple','moderate','difficult') then
    raise exception 'اختر مستوى صعوبة الحالة من الخيارات المتاحة.';
  end if;
  select p.id into v_patient_id from public.profiles p
  where p.user_id=(select auth.uid()) and p.role='patient'::public.account_role and p.is_active;
  if v_patient_id is null then raise exception 'يجب تسجيل الدخول بحساب مريض نشط.'; end if;

  select * into v_booking from public.create_patient_appointment(
    p_doctor_clinic_id,p_starts_at,p_address_snapshot,p_share_address,
    p_share_location,p_latitude,p_longitude
  );
  update public.appointments
  set case_difficulty=p_case_difficulty
  where id=v_booking.appointment_id and patient_id=v_patient_id;
  if not found then raise exception 'تعذر حفظ مستوى صعوبة الحالة.'; end if;
  return query select v_booking.appointment_id,v_booking.appointment_status,v_booking.price_piasters;
end;
$function$;

revoke all on function public.create_patient_appointment(uuid,timestamptz,jsonb,boolean,boolean,numeric,numeric) from public,anon,authenticated;
revoke all on function public.create_patient_appointment_with_difficulty(uuid,timestamptz,jsonb,boolean,boolean,numeric,numeric,text) from public,anon;
grant execute on function public.create_patient_appointment_with_difficulty(uuid,timestamptz,jsonb,boolean,boolean,numeric,numeric,text) to authenticated;

create or replace function public.doctor_complete_appointment(p_appointment_id uuid)
returns table(appointment_id uuid,appointment_status public.appointment_status)
language plpgsql
security definer
set search_path = ''
as $function$
declare v_doctor_id uuid;
begin
  select p.id into v_doctor_id from public.profiles p
  where p.user_id=(select auth.uid()) and p.role='doctor'::public.account_role and p.is_active;
  if v_doctor_id is null then raise exception 'يجب تسجيل الدخول بحساب طبيب نشط.'; end if;
  update public.appointments a
  set status='completed'::public.appointment_status
  where a.id=p_appointment_id and a.doctor_id=v_doctor_id
    and a.status='confirmed'::public.appointment_status
    and a.starts_at<=now();
  if not found then raise exception 'الحجز غير تابع لك أو لم يحن موعد إنهائه.'; end if;
  return query select p_appointment_id,'completed'::public.appointment_status;
end;
$function$;
revoke all on function public.doctor_complete_appointment(uuid) from public,anon;
grant execute on function public.doctor_complete_appointment(uuid) to authenticated;

create table if not exists public.doctor_reviews(
  id uuid primary key default gen_random_uuid(),
  appointment_id uuid not null unique references public.appointments(id) on delete restrict,
  patient_id uuid not null references public.profiles(id) on delete restrict,
  doctor_id uuid not null references public.profiles(id) on delete restrict,
  rating smallint not null check(rating between 1 and 5),
  review text,
  is_visible boolean not null default true,
  created_at timestamptz not null default now(),
  constraint doctor_reviews_review_length check(review is null or char_length(review)<=1000)
);
create index if not exists doctor_reviews_doctor_rating_idx on public.doctor_reviews(doctor_id,rating) where is_visible;
alter table public.doctor_reviews enable row level security;
drop policy if exists doctor_reviews_read_visible on public.doctor_reviews;
create policy doctor_reviews_read_visible on public.doctor_reviews
for select to authenticated using(is_visible or private.is_active_admin());
revoke all on public.doctor_reviews from public,anon,authenticated;
grant select(id,doctor_id,rating,review,is_visible,created_at) on public.doctor_reviews to authenticated;

create or replace function public.patient_submit_doctor_review(
  p_appointment_id uuid,
  p_rating integer,
  p_review text default null
)
returns table(review_id uuid,doctor_id uuid,rating smallint)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_patient_id uuid;
  v_doctor_id uuid;
  v_review_id uuid;
begin
  select p.id into v_patient_id from public.profiles p
  where p.user_id=(select auth.uid()) and p.role='patient'::public.account_role and p.is_active;
  if v_patient_id is null then raise exception 'يجب تسجيل الدخول بحساب مريض نشط.'; end if;
  if p_rating is null or p_rating<1 or p_rating>5 then raise exception 'التقييم يجب أن يكون من نجمة إلى خمس نجوم.'; end if;
  if p_review is not null and char_length(p_review)>1000 then raise exception 'التعليق أطول من الحد المسموح.'; end if;
  select a.doctor_id into v_doctor_id from public.appointments a
  where a.id=p_appointment_id and a.patient_id=v_patient_id
    and a.status='completed'::public.appointment_status and a.starts_at<=now();
  if v_doctor_id is null then raise exception 'يمكنك تقييم الطبيب بعد اكتمال الكشف فقط.'; end if;
  insert into public.doctor_reviews(appointment_id,patient_id,doctor_id,rating,review)
  values(p_appointment_id,v_patient_id,v_doctor_id,p_rating,nullif(btrim(p_review),''))
  returning id into v_review_id;
  return query select v_review_id,v_doctor_id,p_rating::smallint;
exception when unique_violation then raise exception 'سبق أن قيّمت هذا الكشف.';
end;
$function$;
revoke all on function public.patient_submit_doctor_review(uuid,integer,text) from public,anon;
grant execute on function public.patient_submit_doctor_review(uuid,integer,text) to authenticated;

create or replace function public.get_patient_appointment_history()
returns table(
  appointment_id uuid,
  starts_at timestamptz,
  appointment_status public.appointment_status,
  case_difficulty text,
  price_piasters integer,
  doctor_id uuid,
  doctor_name text,
  clinic_name text,
  review_id uuid,
  rating smallint,
  review text
)
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare v_patient_id uuid;
begin
  select p.id into v_patient_id from public.profiles p
  where p.user_id=(select auth.uid()) and p.role='patient'::public.account_role and p.is_active;
  if v_patient_id is null then raise exception 'يجب تسجيل الدخول بحساب مريض نشط.'; end if;
  return query
  select a.id,a.starts_at,a.status,a.case_difficulty,a.price_piasters,
    a.doctor_id,d.full_name,c.name,r.id,r.rating,r.review
  from public.appointments a
  join public.profiles d on d.id=a.doctor_id
  join public.clinics c on c.id=a.clinic_id
  left join public.doctor_reviews r on r.appointment_id=a.id
  where a.patient_id=v_patient_id
  order by a.starts_at desc;
end;
$function$;
revoke all on function public.get_patient_appointment_history() from public,anon;
grant execute on function public.get_patient_appointment_history() to authenticated;

create or replace function public.admin_set_doctor_review_visibility(p_review_id uuid,p_is_visible boolean)
returns table(review_id uuid,is_visible boolean)
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if not private.is_active_admin() then raise exception 'غير مصرح بإدارة تقييمات الأطباء.'; end if;
  update public.doctor_reviews set is_visible=p_is_visible where id=p_review_id;
  if not found then raise exception 'التقييم غير موجود.'; end if;
  return query select p_review_id,p_is_visible;
end;
$function$;
revoke all on function public.admin_set_doctor_review_visibility(uuid,boolean) from public,anon;
grant execute on function public.admin_set_doctor_review_visibility(uuid,boolean) to authenticated;
