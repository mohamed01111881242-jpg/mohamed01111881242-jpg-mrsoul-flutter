-- Synthetic-only row-level isolation tests for prescriptions and prescription items.
-- Requires courier_start_concurrency.sh to have committed its shared fixture first.
-- All additional users, appointments, and prescriptions are rolled back at the end.
begin;

insert into auth.users (id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
values
 ('a1000000-0000-4000-8000-000000000005','authenticated','authenticated','fixture-patient-b@mawaedak.test','',now(),'{}'::jsonb,'{}'::jsonb,now(),now()),
 ('a1000000-0000-4000-8000-000000000006','authenticated','authenticated','fixture-doctor-b@mawaedak.test','',now(),'{}'::jsonb,'{}'::jsonb,now(),now())
on conflict (id) do nothing;

insert into public.profiles (id,user_id,full_name,role,area,is_active)
values
 ('a2000000-0000-4000-8000-000000000005','a1000000-0000-4000-8000-000000000005','Fixture Patient B','patient','العبور',true),
 ('a2000000-0000-4000-8000-000000000006','a1000000-0000-4000-8000-000000000006','Fixture Doctor B','doctor','العبور',true)
on conflict (id) do nothing;

insert into public.appointments (id,patient_id,doctor_id,clinic_id,starts_at,status,price_piasters)
values
 ('a4000000-0000-4000-8000-000000000005','a2000000-0000-4000-8000-000000000005','a2000000-0000-4000-8000-000000000006','a3000000-0000-4000-8000-000000000001',now(),'completed',0)
on conflict (id) do nothing;

insert into public.prescriptions (id,appointment_id,patient_id,doctor_id,status,issued_at)
values
 ('a5000000-0000-4000-8000-000000000005','a4000000-0000-4000-8000-000000000005','a2000000-0000-4000-8000-000000000005','a2000000-0000-4000-8000-000000000006','issued',now())
on conflict (id) do nothing;

insert into public.prescription_items (id,prescription_id,medicine_name,dosage,quantity,sort_order)
values
 ('a6000000-0000-4000-8000-000000000005','a5000000-0000-4000-8000-000000000005','Fixture medicine B','once daily','1',1)
on conflict (id) do nothing;

-- Patient A must see only their own two prescriptions and their two items.
set local role authenticated;
select set_config('request.jwt.claim.role','authenticated',true);
select set_config('request.jwt.claim.sub','a1000000-0000-4000-8000-000000000001',true);
do $patient_a$
declare v_prescriptions integer; v_items integer;
begin
  select count(*) into v_prescriptions from public.prescriptions;
  select count(*) into v_items from public.prescription_items;
  if v_prescriptions<>2 or v_items<>2 then
    raise exception 'Patient A isolation failed: prescriptions %, items %.',v_prescriptions,v_items;
  end if;
end
$patient_a$;

-- Patient B must see only the prescription issued to Patient B.
select set_config('request.jwt.claim.sub','a1000000-0000-4000-8000-000000000005',true);
do $patient_b$
declare v_prescriptions integer; v_items integer;
begin
  select count(*) into v_prescriptions from public.prescriptions;
  select count(*) into v_items from public.prescription_items;
  if v_prescriptions<>1 or v_items<>1 then
    raise exception 'Patient B isolation failed: prescriptions %, items %.',v_prescriptions,v_items;
  end if;
end
$patient_b$;

-- Doctor A must see only prescriptions authored for appointments assigned to Doctor A.
select set_config('request.jwt.claim.sub','a1000000-0000-4000-8000-000000000002',true);
do $doctor_a$
declare v_prescriptions integer; v_items integer;
begin
  select count(*) into v_prescriptions from public.prescriptions;
  select count(*) into v_items from public.prescription_items;
  if v_prescriptions<>2 or v_items<>2 then
    raise exception 'Doctor A isolation failed: prescriptions %, items %.',v_prescriptions,v_items;
  end if;
end
$doctor_a$;

-- Doctor B must see only the prescription they authored.
select set_config('request.jwt.claim.sub','a1000000-0000-4000-8000-000000000006',true);
do $doctor_b$
declare v_prescriptions integer; v_items integer;
begin
  select count(*) into v_prescriptions from public.prescriptions;
  select count(*) into v_items from public.prescription_items;
  if v_prescriptions<>1 or v_items<>1 then
    raise exception 'Doctor B isolation failed: prescriptions %, items %.',v_prescriptions,v_items;
  end if;
end
$doctor_b$;

-- Disable Patient A and Doctor A while preserving their JWTs; both must lose access immediately.
reset role;
update public.profiles set is_active=false
where id in (
 'a2000000-0000-4000-8000-000000000001',
 'a2000000-0000-4000-8000-000000000002'
);
set local role authenticated;

select set_config('request.jwt.claim.sub','a1000000-0000-4000-8000-000000000001',true);
do $inactive_patient$
declare v_count integer;
begin
  select count(*) into v_count from public.prescriptions;
  if v_count<>0 then raise exception 'Inactive patient retained access to % prescriptions.',v_count; end if;
end
$inactive_patient$;

select set_config('request.jwt.claim.sub','a1000000-0000-4000-8000-000000000002',true);
do $inactive_doctor$
declare v_count integer;
begin
  select count(*) into v_count from public.prescriptions;
  if v_count<>0 then raise exception 'Inactive doctor retained access to % prescriptions.',v_count; end if;
end
$inactive_doctor$;

rollback;
