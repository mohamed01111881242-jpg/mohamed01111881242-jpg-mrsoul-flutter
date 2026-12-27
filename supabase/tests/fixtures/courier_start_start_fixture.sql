-- Synthetic-only fixture for the courier_start_delivery_server start/start concurrency test.
-- Run ONLY after the complete migration replay in an isolated local Supabase database.
-- Fixed UUIDs make the two independent psql sessions deterministic.
begin;

insert into auth.users (id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
values
 ('a1000000-0000-4000-8000-000000000001','authenticated','authenticated','fixture-patient@mawaedak.test','',now(),'{}'::jsonb,'{}'::jsonb,now(),now()),
 ('a1000000-0000-4000-8000-000000000002','authenticated','authenticated','fixture-doctor@mawaedak.test','',now(),'{}'::jsonb,'{}'::jsonb,now(),now()),
 ('a1000000-0000-4000-8000-000000000003','authenticated','authenticated','fixture-courier@mawaedak.test','',now(),'{}'::jsonb,'{}'::jsonb,now(),now()),
 ('a1000000-0000-4000-8000-000000000004','authenticated','authenticated','fixture-pharmacy@mawaedak.test','',now(),'{}'::jsonb,'{}'::jsonb,now(),now())
on conflict (id) do nothing;

insert into public.profiles (id,user_id,full_name,role,area,is_active,courier_kind)
values
 ('a2000000-0000-4000-8000-000000000001','a1000000-0000-4000-8000-000000000001','Fixture Patient','patient','العبور',true,'platform'),
 ('a2000000-0000-4000-8000-000000000002','a1000000-0000-4000-8000-000000000002','Fixture Doctor','doctor','العبور',true,'platform'),
 ('a2000000-0000-4000-8000-000000000003','a1000000-0000-4000-8000-000000000003','Fixture Courier','courier','العبور',true,'platform'),
 ('a2000000-0000-4000-8000-000000000004','a1000000-0000-4000-8000-000000000004','Fixture Pharmacy','pharmacy','العبور',true,'platform')
on conflict (id) do nothing;

insert into public.clinics (id,name,address,area,is_active)
values ('a3000000-0000-4000-8000-000000000001','Fixture Clinic','Fixture address, Obour','العبور',true)
on conflict (id) do nothing;

insert into public.pharmacies (id,profile_id,name,address,area,is_verified,is_active)
values ('a3100000-0000-4000-8000-000000000001','a2000000-0000-4000-8000-000000000004','Fixture Pharmacy','Fixture pharmacy address','العبور',true,true)
on conflict (id) do nothing;

insert into public.appointments (id,patient_id,doctor_id,clinic_id,starts_at,status,price_piasters)
values
 ('a4000000-0000-4000-8000-000000000001','a2000000-0000-4000-8000-000000000001','a2000000-0000-4000-8000-000000000002','a3000000-0000-4000-8000-000000000001',now(),'completed',0),
 ('a4000000-0000-4000-8000-000000000002','a2000000-0000-4000-8000-000000000001','a2000000-0000-4000-8000-000000000002','a3000000-0000-4000-8000-000000000001',now(),'completed',0)
on conflict (id) do nothing;

insert into public.prescriptions (id,appointment_id,patient_id,doctor_id,status,issued_at)
values
 ('a5000000-0000-4000-8000-000000000001','a4000000-0000-4000-8000-000000000001','a2000000-0000-4000-8000-000000000001','a2000000-0000-4000-8000-000000000002','issued',now()),
 ('a5000000-0000-4000-8000-000000000002','a4000000-0000-4000-8000-000000000002','a2000000-0000-4000-8000-000000000001','a2000000-0000-4000-8000-000000000002','issued',now())
on conflict (id) do nothing;

insert into public.prescription_items (id,prescription_id,medicine_name,dosage,quantity,sort_order)
values
 ('a6000000-0000-4000-8000-000000000001','a5000000-0000-4000-8000-000000000001','Fixture medicine A','once daily','1',1),
 ('a6000000-0000-4000-8000-000000000002','a5000000-0000-4000-8000-000000000002','Fixture medicine B','once daily','1',1)
on conflict (id) do nothing;

insert into public.pharmacy_orders (id,prescription_id,patient_id,status,delivery_address,delivery_area,delivery_latitude,delivery_longitude,items_subtotal_piasters)
values
 ('a7000000-0000-4000-8000-000000000001','a5000000-0000-4000-8000-000000000001','a2000000-0000-4000-8000-000000000001','approved','Fixture delivery address, Obour','العبور',30.2280,31.4590,1000),
 ('a7000000-0000-4000-8000-000000000002','a5000000-0000-4000-8000-000000000002','a2000000-0000-4000-8000-000000000001','approved','Fixture delivery address, Obour','العبور',30.2280,31.4590,1000)
on conflict (id) do nothing;

insert into public.pharmacy_quotes (id,order_id,pharmacy_id,status,items_subtotal_piasters,prepared_at,prepared_by)
values
 ('a7100000-0000-4000-8000-000000000001','a7000000-0000-4000-8000-000000000001','a3100000-0000-4000-8000-000000000001','accepted',1000,now(),'a2000000-0000-4000-8000-000000000004'),
 ('a7100000-0000-4000-8000-000000000002','a7000000-0000-4000-8000-000000000002','a3100000-0000-4000-8000-000000000001','accepted',1000,now(),'a2000000-0000-4000-8000-000000000004')
on conflict (id) do nothing;

insert into public.delivery_jobs (
 id,order_id,courier_profile_id,status,billing_distance_km,rate_per_km_piasters,
 courier_share_percent,platform_share_percent,delivery_fee_piasters,
 courier_share_piasters,platform_share_piasters,cash_collected,assigned_at,
 billing_distance_source,settings_snapshot
)
values
 ('a8000000-0000-4000-8000-000000000001','a7000000-0000-4000-8000-000000000001','a2000000-0000-4000-8000-000000000003','assigned',0,1000,85,15,0,0,0,false,now(),'map',
  '{"price_per_km_piasters":1000,"courier_share_percent":85,"platform_share_percent":15,"minimum_delivery_fee_piasters":0,"maximum_delivery_fee_piasters":null,"courier_debt_limit_piasters":200,"gps_audit_enabled":false}'::jsonb),
 ('a8000000-0000-4000-8000-000000000002','a7000000-0000-4000-8000-000000000002','a2000000-0000-4000-8000-000000000003','assigned',0,1000,85,15,0,0,0,false,now(),'map',
  '{"price_per_km_piasters":1000,"courier_share_percent":85,"platform_share_percent":15,"minimum_delivery_fee_piasters":0,"maximum_delivery_fee_piasters":null,"courier_debt_limit_piasters":200,"gps_audit_enabled":false}'::jsonb)
on conflict (id) do nothing;

-- The real RPC rejects jobs with a pharmacy stop lacking coordinates.
insert into public.delivery_stops (id,delivery_job_id,stop_order,address_snapshot,latitude,longitude)
values
 ('a9000000-0000-4000-8000-000000000001','a8000000-0000-4000-8000-000000000001',1,'Fixture pharmacy stop',30.2290,31.4600),
 ('a9000000-0000-4000-8000-000000000002','a8000000-0000-4000-8000-000000000002',1,'Fixture pharmacy stop',30.2290,31.4600)
on conflict (id) do nothing;

commit;

-- Expected arithmetic for each call: 1 km * 1,000 piasters = 1,000 piasters;
-- platform share = 15% = 150 piasters. Debt limit is 200: one platform share (150) fits, while two reserved
-- platform shares (300) exceed the limit. Exactly one concurrent start should commit.
