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
  ('10000000-0000-4000-8000-000000000007','authenticated','authenticated','mawedak-test-pharmacy-b@example.invalid','',now(),'{"provider":"email","providers":["email"]}'::jsonb,'{"full_name":"Synthetic Pharmacy B"}'::jsonb,now(),now())
on conflict (id) do nothing;

insert into public.profiles(id,user_id,full_name,role,area,is_active) values
  ('20000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001','Synthetic Patient A','patient','العبور',true),
  ('20000000-0000-4000-8000-000000000002','10000000-0000-4000-8000-000000000002','Synthetic Patient B','patient','العبور',true),
  ('20000000-0000-4000-8000-000000000003','10000000-0000-4000-8000-000000000003','Synthetic Doctor A','doctor','العبور',true),
  ('20000000-0000-4000-8000-000000000004','10000000-0000-4000-8000-000000000004','Synthetic Doctor B','doctor','العبور',true),
  ('20000000-0000-4000-8000-000000000005','10000000-0000-4000-8000-000000000005','Synthetic Pharmacy','pharmacy','العبور',true),
  ('20000000-0000-4000-8000-000000000006','10000000-0000-4000-8000-000000000006','Synthetic Courier','courier','العبور',true),
  ('20000000-0000-4000-8000-000000000007','10000000-0000-4000-8000-000000000007','Synthetic Pharmacy B','pharmacy','العبور',true)
on conflict (id) do nothing;

-- Pharmacy operational identity is separate from the profile and must be present,
-- active, and verified for pharmacy RPCs. Keep this fixture synthetic and rollback-only.
insert into public.pharmacies(id,profile_id,name,address,area,license_number,is_verified,is_active)
values (
  '50000000-0000-4000-8000-000000000005',
  '20000000-0000-4000-8000-000000000005',
  'Synthetic Test Pharmacy','عنوان اختبار غير حقيقي','العبور','SYNTHETIC-LIC-005',true,true
) on conflict (id) do nothing;

update public.pharmacies
set created_at=now()-interval '1 day',delivery_available=true,latitude=30.15,longitude=31.35
where id='50000000-0000-4000-8000-000000000005';
insert into public.pharmacies(id,profile_id,name,address,area,latitude,longitude,license_number,is_verified,is_active,delivery_available,created_at)
values ('50000000-0000-4000-8000-000000000007','20000000-0000-4000-8000-000000000007',
  'Synthetic Test Pharmacy B','عنوان اختبار غير حقيقي 2','العبور',30.20,31.40,'SYNTHETIC-LIC-007',true,true,true,now())
on conflict (id) do nothing;

-- Make pharmacy ordering deterministic even if the isolated database contains unrelated demo fixtures.
update public.pharmacies set is_active=false
where area='العبور'
  and id not in (
    '50000000-0000-4000-8000-000000000005',
    '50000000-0000-4000-8000-000000000007'
  );

-- Enable only the synthetic launch-area fixture for this rollback-only workflow test.
update public.service_areas set pharmacy_orders_enabled=true,delivery_enabled=true,courier_model='mixed' where name='العبور';
update public.delivery_settings set pharmacy_orders_enabled=true where id=1;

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
    '[{"medicine_name":"Synthetic medicine","strength":"10 mg","dosage":"once daily","duration":"5 days","quantity":"5","instructions":"Synthetic test only"},{"medicine_name":"Synthetic second medicine","strength":"5 mg","dosage":"once daily","duration":"3 days","quantity":"3","instructions":"Synthetic test only"}]'::jsonb
  );
  select count(*) into n from public.prescriptions
  where appointment_id='40000000-0000-4000-8000-000000000001'
    and doctor_id='20000000-0000-4000-8000-000000000003' and status='issued';
  if n<>1 then raise exception 'Doctor prescription positive path did not persist exactly one prescription.'; end if;
  -- Switch the JWT identity to Doctor B before testing cross-doctor access.
  perform set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000004',true);
  perform set_config('request.jwt.claims','{"sub":"10000000-0000-4000-8000-000000000004","role":"authenticated"}',true);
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

-- End-to-end pharmacy split: first pharmacy supplies one item, forwards only the missing item,
-- second pharmacy supplies that item, patient approves both offers, and both pharmacies confirm preparation.
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000001',true);
select set_config('request.jwt.claims','{"sub":"10000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
do $pharmacy_flow$
declare
  v_prescription uuid;
  v_order uuid;
  v_quote_a uuid;
  v_quote_b uuid;
  v_item_a uuid;
  v_item_b uuid;
  v_forwarded integer;
  v_status public.pharmacy_order_status;
  v_total integer;
begin
  select id into v_prescription from public.prescriptions
  where appointment_id='40000000-0000-4000-8000-000000000001' and status='issued';
  select id into v_item_a from public.prescription_items
  where prescription_id=v_prescription and medicine_name='Synthetic medicine';
  select id into v_item_b from public.prescription_items
  where prescription_id=v_prescription and medicine_name='Synthetic second medicine';
  if v_prescription is null or v_item_a is null or v_item_b is null then
    raise exception 'Synthetic prescription fixture is incomplete.';
  end if;

  select order_id into v_order
  from public.patient_request_pharmacy_delivery(v_prescription,'عنوان توصيل اختباري غير حقيقي','العبور',30.10,31.30);
  if v_order is null then raise exception 'Patient pharmacy delivery request was not created.'; end if;
  select id into v_quote_a from public.pharmacy_quotes
  where order_id=v_order and pharmacy_id='50000000-0000-4000-8000-000000000005';
  if v_quote_a is null then raise exception 'First pharmacy was not selected deterministically.'; end if;

  perform set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000005',true);
  perform set_config('request.jwt.claims','{"sub":"10000000-0000-4000-8000-000000000005","role":"authenticated"}',true);
  select forwarded_items,order_status into v_forwarded,v_status
  from public.pharmacy_submit_quote(v_quote_a,
    jsonb_build_array(
      jsonb_build_object('prescription_item_id',v_item_a,'available',true,'unit_price_piasters',1250),
      jsonb_build_object('prescription_item_id',v_item_b,'available',false)
    ));
  if v_forwarded<>1 or v_status<>'awaiting_quotes'::public.pharmacy_order_status then
    raise exception 'First pharmacy must forward exactly one missing item; forwarded %, status %.',v_forwarded,v_status;
  end if;
  if exists(select 1 from public.pharmacy_quote_items qi
    join public.pharmacy_quotes q on q.id=qi.quote_id
    where q.order_id=v_order and q.pharmacy_id='50000000-0000-4000-8000-000000000007'
      and qi.prescription_item_id<>v_item_b) then
    raise exception 'The second pharmacy received an item already available at the first pharmacy.';
  end if;

  select id into v_quote_b from public.pharmacy_quotes
  where order_id=v_order and pharmacy_id='50000000-0000-4000-8000-000000000007';
  if v_quote_b is null then raise exception 'Missing item was not forwarded to the second pharmacy.'; end if;

  perform set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000007',true);
  perform set_config('request.jwt.claims','{"sub":"10000000-0000-4000-8000-000000000007","role":"authenticated"}',true);
  select forwarded_items,order_status into v_forwarded,v_status
  from public.pharmacy_submit_quote(v_quote_b,
    jsonb_build_array(jsonb_build_object('prescription_item_id',v_item_b,'available',true,'unit_price_piasters',875)));
  if v_forwarded<>0 or v_status<>'awaiting_patient_approval'::public.pharmacy_order_status then
    raise exception 'Second pharmacy response did not complete quote collection.';
  end if;

  perform set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000001',true);
  perform set_config('request.jwt.claims','{"sub":"10000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
  select items_subtotal_piasters into v_total
  from public.patient_approve_pharmacy_split(v_order,array[v_quote_a,v_quote_b],false);
  if v_total<>2125 then raise exception 'Patient-approved split total mismatch: expected 2125 piasters, got %.',v_total; end if;
  if (select status from public.pharmacy_orders where id=v_order)<>'approved'::public.pharmacy_order_status then
    raise exception 'Patient approval did not move the pharmacy order to approved.';
  end if;

  perform set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000005',true);
  perform set_config('request.jwt.claims','{"sub":"10000000-0000-4000-8000-000000000005","role":"authenticated"}',true);
  perform * from public.pharmacy_mark_quote_ready(v_quote_a);
  perform set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000007',true);
  perform set_config('request.jwt.claims','{"sub":"10000000-0000-4000-8000-000000000007","role":"authenticated"}',true);
  perform * from public.pharmacy_mark_quote_ready(v_quote_b);

  if (select count(*) from public.pharmacy_quotes
      where order_id=v_order and status='accepted' and prepared_at is not null)<>2 then
    raise exception 'Both accepted pharmacies must confirm preparation before dispatch.';
  end if;
end
$pharmacy_flow$;

-- Notification ownership is checked as the privileged test role because the patient must not
-- be able to read pharmacy-only notifications under notifications_read_own RLS.
reset role;
do $notification_audit$
declare v_order uuid;
begin
  select o.id into v_order
  from public.pharmacy_orders o
  join public.prescriptions pr on pr.id=o.prescription_id
  where pr.appointment_id='40000000-0000-4000-8000-000000000001';
  if v_order is null then raise exception 'Synthetic pharmacy order is missing for notification audit.'; end if;
  if not exists(
    select 1 from public.notifications n
    join public.pharmacy_quotes q on q.order_id=n.related_id
    join public.pharmacies ph on ph.id=q.pharmacy_id
    where n.event_type='pharmacy_quote_requested' and n.related_id=v_order
      and q.pharmacy_id='50000000-0000-4000-8000-000000000005'
      and n.recipient_profile_id=ph.profile_id
      and n.recipient_profile_id<>ph.id
  ) then raise exception 'Initial pharmacy notice must target the selected pharmacy profile.'; end if;
  if not exists(
    select 1 from public.notifications n
    join public.pharmacy_quotes q on q.order_id=n.related_id
    join public.pharmacies ph on ph.id=q.pharmacy_id
    where n.event_type='pharmacy_missing_items_forwarded' and n.related_id=v_order
      and q.pharmacy_id='50000000-0000-4000-8000-000000000007'
      and n.recipient_profile_id=ph.profile_id
      and n.recipient_profile_id<>ph.id
  ) then raise exception 'Missing-item notice must target the next pharmacy profile.'; end if;
end
$notification_audit$;
set local role authenticated;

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

rollback;
