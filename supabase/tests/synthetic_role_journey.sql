-- Synthetic role smoke + positive workflow regression. All fixtures are disposable and rolled back.
begin;

-- Create isolated Auth identities and matching active profiles. No real user data is used.
insert into auth.users (
  id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at
) values
  ('10000000-0000-4000-8000-000000000001','authenticated','authenticated','mawedak-test-patient-a@example.invalid','',now(),'{"provider":"email","providers":["email"]}'::jsonb,'{"full_name":"Synthetic Patient A"}'::jsonb,now(),now()),
  ('10000000-0000-4000-8000-000000000002','authenticated','authenticated','mawedak-test-patient-b@example.invalid','',now(),'{"provider":"email","providers":["email"]}'::jsonb,'{"full_name":"Synthetic Patient B"}'::jsonb,now(),now()),
  ('10000000-0000-4000-8000-000000000003','authenticated','authenticated','mawedak-test-doctor-a@example.invalid','',now(),'{"provider":"email","providers":["email"]}'::jsonb,'{"full_name":"Synthetic Doctor A"}'::jsonb,now(),now()),
  ('10000000-0000-4000-8000-000000000004','authenticated','authenticated','mawedak-test-doctor-b@example.invalid','',now(),'{"provider":"email","providers":["email"]}'::jsonb,'{"full_name":"Synthetic Doctor B"}'::jsonb,now(),now()),
  ('10000000-0000-4000-8000-000000000005','authenticated','authenticated','mawedak-test-pharmacy@example.invalid','',now(),'{"provider":"email","providers":["email"]}'::jsonb,'{"full_name":"Synthetic Pharmacy"}'::jsonb,now(),now()),
  ('10000000-0000-4000-8000-000000000006','authenticated','authenticated','mawedak-test-courier@example.invalid','',now(),'{"provider":"email","providers":["email"]}'::jsonb,'{"full_name":"Synthetic Courier"}'::jsonb,now(),now()),
  ('10000000-0000-4000-8000-000000000007','authenticated','authenticated','mawedak-test-admin@example.invalid','',now(),'{"provider":"email","providers":["email"]}'::jsonb,'{"full_name":"Synthetic Admin"}'::jsonb,now(),now())
on conflict (id) do nothing;

insert into public.profiles(id,user_id,full_name,role,area,is_active) values
  ('20000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001','Synthetic Patient A','patient','العبور',true),
  ('20000000-0000-4000-8000-000000000002','10000000-0000-4000-8000-000000000002','Synthetic Patient B','patient','العبور',true),
  ('20000000-0000-4000-8000-000000000003','10000000-0000-4000-8000-000000000003','Synthetic Doctor A','doctor','العبور',true),
  ('20000000-0000-4000-8000-000000000004','10000000-0000-4000-8000-000000000004','Synthetic Doctor B','doctor','العبور',true),
  ('20000000-0000-4000-8000-000000000005','10000000-0000-4000-8000-000000000005','Synthetic Pharmacy','pharmacy','العبور',true),
  ('20000000-0000-4000-8000-000000000006','10000000-0000-4000-8000-000000000006','Synthetic Courier','courier','العبور',true),
  ('20000000-0000-4000-8000-000000000007','10000000-0000-4000-8000-000000000007','Synthetic Admin','admin','العبور',true)
on conflict (id) do nothing;

insert into public.clinics(id,name,address,area,is_active)
values ('30000000-0000-4000-8000-000000000001','Synthetic Test Clinic','عنوان اختبار غير حقيقي','العبور',true)
on conflict (id) do nothing;

insert into public.appointments(
  id,patient_id,doctor_id,clinic_id,starts_at,status,price_piasters
) values (
  '40000000-0000-4000-8000-000000000001',
  '20000000-0000-4000-8000-000000000001',
  '20000000-0000-4000-8000-000000000003',
  '30000000-0000-4000-8000-000000000001',
  now()-interval '2 hours','confirmed',25000
) on conflict (id) do nothing;

set local role authenticated;

-- Patient can read their own history, not another patient's history.
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000001',true);
select set_config('request.jwt.claim.role','authenticated',true);
select set_config('request.jwt.claims','{"sub":"10000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
do $test$
declare n integer;
begin
  select count(*) into n from public.profiles;
  if n<>1 then raise exception 'Patient profile RLS leak: expected 1 own profile, received %',n; end if;
  select count(*) into n from public.get_patient_appointment_history();
  if n<>1 then raise exception 'Patient history positive path failed: expected 1 own appointment, received %',n; end if;
  begin
    perform * from public.doctor_issue_prescription(
      '40000000-0000-4000-8000-000000000001',null,null,null,
      '[{"medicine_name":"Synthetic medicine","dosage":"once daily","quantity":"1"}]'::jsonb
    );
    raise exception 'FAIL: patient invoked doctor prescription RPC';
  exception when others then
    if sqlerrm='FAIL: patient invoked doctor prescription RPC' then raise; end if;
    if sqlerrm not like '%حساب طبيب نشط%' then raise exception 'Unexpected wrong-role denial: %',sqlerrm; end if;
  end;
end
$test$;

-- The assigned doctor can issue a prescription; a different active doctor cannot.
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000003',true);
select set_config('request.jwt.claims','{"sub":"10000000-0000-4000-8000-000000000003","role":"authenticated"}',true);
do $test$
declare n integer;
begin
  perform * from public.doctor_issue_prescription(
    '40000000-0000-4000-8000-000000000001',
    'Synthetic test note',now()+interval '14 days','Synthetic follow-up',
    '[{"medicine_name":"Synthetic medicine","strength":"10 mg","dosage":"once daily","duration":"5 days","quantity":"5","instructions":"Synthetic test only"}]'::jsonb
  );
  select count(*) into n from public.prescriptions
  where appointment_id='40000000-0000-4000-8000-000000000001'
    and doctor_id='20000000-0000-4000-8000-000000000003' and status='issued';
  if n<>1 then raise exception 'Doctor prescription positive path did not persist exactly one prescription.'; end if;
  begin
    perform * from public.doctor_issue_prescription(
      '40000000-0000-4000-8000-000000000001',null,null,null,
      '[{"medicine_name":"Unauthorized"}]'::jsonb
    );
    raise exception 'FAIL: unrelated doctor issued another doctor appointment prescription';
  exception when others then
    if sqlerrm='FAIL: unrelated doctor issued another doctor appointment prescription' then raise; end if;
    if sqlerrm not like '%لا يتبع حسابك%' then raise exception 'Unexpected cross-doctor denial: %',sqlerrm; end if;
  end;
end
$test$;

-- Each operational role passes its own authenticated entry point and is denied another role's entry point.
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000005',true);
select set_config('request.jwt.claims','{"sub":"10000000-0000-4000-8000-000000000005","role":"authenticated"}',true);
do $test$
begin
  perform * from public.pharmacy_get_my_pending_quotes();
  begin
    perform * from public.courier_get_my_delivery_jobs();
    raise exception 'FAIL: pharmacy entered courier workflow';
  exception when others then
    if sqlerrm='FAIL: pharmacy entered courier workflow' then raise; end if;
    if sqlerrm not like '%حساب مندوب منصة نشط%' then raise exception 'Unexpected pharmacy/courier denial: %',sqlerrm; end if;
  end;
end
$test$;

select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000006',true);
select set_config('request.jwt.claims','{"sub":"10000000-0000-4000-8000-000000000006","role":"authenticated"}',true);
do $test$
begin
  perform * from public.courier_get_my_delivery_jobs();
  begin
    perform * from public.pharmacy_get_my_pending_quotes();
    raise exception 'FAIL: courier entered pharmacy workflow';
  exception when others then
    if sqlerrm='FAIL: courier entered pharmacy workflow' then raise; end if;
    if sqlerrm not like '%حساب صيدلية مفعّل%' then raise exception 'Unexpected courier/pharmacy denial: %',sqlerrm; end if;
  end;
end
$test$;

select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000007',true);
select set_config('request.jwt.claims','{"sub":"10000000-0000-4000-8000-000000000007","role":"authenticated"}',true);
do $test$
begin
  perform * from public.admin_get_courier_financials();
  begin
    perform * from public.courier_get_my_delivery_jobs();
    raise exception 'FAIL: admin without courier role entered courier workflow';
  exception when others then
    if sqlerrm='FAIL: admin without courier role entered courier workflow' then raise; end if;
    if sqlerrm not like '%حساب مندوب منصة نشط%' then raise exception 'Unexpected admin/courier denial: %',sqlerrm; end if;
  end;
end
$test$;

rollback;
