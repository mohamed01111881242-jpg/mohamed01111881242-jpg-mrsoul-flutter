-- Synthetic-only pharmacy and delivery read isolation tests.
-- Requires courier_start_concurrency.sh to have committed its shared fixtures.
-- All additional data and temporary account deactivations are rolled back.
begin;

insert into auth.users (id,aud,role,email,encrypted_password,email_confirmed_at,raw_app_meta_data,raw_user_meta_data,created_at,updated_at)
values
 ('a1000000-0000-4000-8000-000000000007','authenticated','authenticated','fixture-patient-c@mawaedak.test','',now(),'{}'::jsonb,'{}'::jsonb,now(),now()),
 ('a1000000-0000-4000-8000-000000000008','authenticated','authenticated','fixture-pharmacy-b@mawaedak.test','',now(),'{}'::jsonb,'{}'::jsonb,now(),now()),
 ('a1000000-0000-4000-8000-000000000009','authenticated','authenticated','fixture-courier-b@mawaedak.test','',now(),'{}'::jsonb,'{}'::jsonb,now(),now())
on conflict (id) do nothing;

insert into public.profiles (id,user_id,full_name,role,area,is_active)
values
 ('a2000000-0000-4000-8000-000000000007','a1000000-0000-4000-8000-000000000007','Fixture Patient C','patient','العبور',true),
 ('a2000000-0000-4000-8000-000000000008','a1000000-0000-4000-8000-000000000008','Fixture Pharmacy B','pharmacy','العبور',true),
 ('a2000000-0000-4000-8000-000000000009','a1000000-0000-4000-8000-000000000009','Fixture Courier B','courier','العبور',true)
on conflict (id) do nothing;

insert into public.pharmacies (id,profile_id,name,address,area,is_verified,is_active)
values ('a3100000-0000-4000-8000-000000000002','a2000000-0000-4000-8000-000000000008','Fixture Pharmacy B','Fixture pharmacy B address','العبور',true,true)
on conflict (id) do nothing;

insert into public.pharmacy_quotes (id,order_id,pharmacy_id,status,items_subtotal_piasters,prepared_at,prepared_by)
values ('a7100000-0000-4000-8000-000000000003','a7000000-0000-4000-8000-000000000001','a3100000-0000-4000-8000-000000000002','accepted',500,'now()'::timestamptz,'a2000000-0000-4000-8000-000000000008')
on conflict (id) do nothing;

insert into public.pharmacy_quote_items (id,quote_id,prescription_item_id,available,offered_medicine_name,quantity,unit_price_piasters)
values
 ('a7200000-0000-4000-8000-000000000001','a7100000-0000-4000-8000-000000000001','a6000000-0000-4000-8000-000000000001',true,'Fixture medicine A','1',500),
 ('a7200000-0000-4000-8000-000000000002','a7100000-0000-4000-8000-000000000002','a6000000-0000-4000-8000-000000000002',true,'Fixture medicine B','1',500),
 ('a7200000-0000-4000-8000-000000000003','a7100000-0000-4000-8000-000000000003','a6000000-0000-4000-8000-000000000001',true,'Fixture medicine A','1',500)
on conflict (id) do nothing;

set local role authenticated;
select set_config('request.jwt.claim.role','authenticated',true);

-- The patient sees only their own orders and the quotes/items attached to those orders.
select set_config('request.jwt.claim.sub','a1000000-0000-4000-8000-000000000001',true);
do $patient_a$
declare v_orders integer; v_quotes integer; v_items integer; v_jobs integer; v_stops integer;
begin
 select count(*) into v_orders from public.pharmacy_orders;
 select count(*) into v_quotes from public.pharmacy_quotes;
 select count(*) into v_items from public.pharmacy_quote_items;
 select count(*) into v_jobs from public.delivery_jobs;
 select count(*) into v_stops from public.delivery_stops;
 if (v_orders,v_quotes,v_items,v_jobs,v_stops)<>(2,3,3,2,2) then
   raise exception 'Patient A visibility mismatch: orders %, quotes %, items %, jobs %, stops %.',v_orders,v_quotes,v_items,v_jobs,v_stops;
 end if;
end
$patient_a$;

-- Another patient with no orders must see none of these operational records.
select set_config('request.jwt.claim.sub','a1000000-0000-4000-8000-000000000007',true);
do $patient_b$
declare v_orders integer; v_quotes integer; v_items integer; v_jobs integer; v_stops integer;
begin
 select count(*) into v_orders from public.pharmacy_orders;
 select count(*) into v_quotes from public.pharmacy_quotes;
 select count(*) into v_items from public.pharmacy_quote_items;
 select count(*) into v_jobs from public.delivery_jobs;
 select count(*) into v_stops from public.delivery_stops;
 if (v_orders,v_quotes,v_items,v_jobs,v_stops)<>(0,0,0,0,0) then
   raise exception 'Unrelated patient can see records: orders %, quotes %, items %, jobs %, stops %.',v_orders,v_quotes,v_items,v_jobs,v_stops;
 end if;
end
$patient_b$;

-- Each pharmacy sees only its own quotes and quoted items, never the other pharmacy's offer.
select set_config('request.jwt.claim.sub','a1000000-0000-4000-8000-000000000004',true);
do $pharmacy_a$
declare v_quotes integer; v_items integer;
begin
 select count(*) into v_quotes from public.pharmacy_quotes;
 select count(*) into v_items from public.pharmacy_quote_items;
 if (v_quotes,v_items)<>(2,2) then
   raise exception 'Pharmacy A visibility mismatch: quotes %, items %.',v_quotes,v_items;
 end if;
end
$pharmacy_a$;

select set_config('request.jwt.claim.sub','a1000000-0000-4000-8000-000000000008',true);
do $pharmacy_b$
declare v_quotes integer; v_items integer;
begin
 select count(*) into v_quotes from public.pharmacy_quotes;
 select count(*) into v_items from public.pharmacy_quote_items;
 if (v_quotes,v_items)<>(1,1) then
   raise exception 'Pharmacy B visibility mismatch: quotes %, items %.',v_quotes,v_items;
 end if;
end
$pharmacy_b$;

-- Only the assigned active courier sees the delivery jobs and their stops.
select set_config('request.jwt.claim.sub','a1000000-0000-4000-8000-000000000003',true);
do $courier_a$
declare v_jobs integer; v_stops integer;
begin
 select count(*) into v_jobs from public.delivery_jobs;
 select count(*) into v_stops from public.delivery_stops;
 if (v_jobs,v_stops)<>(2,2) then
   raise exception 'Courier A visibility mismatch: jobs %, stops %.',v_jobs,v_stops;
 end if;
end
$courier_a$;

select set_config('request.jwt.claim.sub','a1000000-0000-4000-8000-000000000009',true);
do $courier_b$
declare v_jobs integer; v_stops integer;
begin
 select count(*) into v_jobs from public.delivery_jobs;
 select count(*) into v_stops from public.delivery_stops;
 if (v_jobs,v_stops)<>(0,0) then
   raise exception 'Unassigned courier can see jobs %, stops %.',v_jobs,v_stops;
 end if;
end
$courier_b$;

-- Existing JWTs lose operational visibility immediately when patient/pharmacy/courier is disabled.
reset role;
update public.profiles set is_active=false
where id in (
 'a2000000-0000-4000-8000-000000000001',
 'a2000000-0000-4000-8000-000000000004',
 'a2000000-0000-4000-8000-000000000003'
);
set local role authenticated;

select set_config('request.jwt.claim.sub','a1000000-0000-4000-8000-000000000001',true);
do $inactive_patient$
declare v_orders integer; v_quotes integer; v_items integer; v_jobs integer; v_stops integer;
begin
 select count(*) into v_orders from public.pharmacy_orders;
 select count(*) into v_quotes from public.pharmacy_quotes;
 select count(*) into v_items from public.pharmacy_quote_items;
 select count(*) into v_jobs from public.delivery_jobs;
 select count(*) into v_stops from public.delivery_stops;
 if (v_orders,v_quotes,v_items,v_jobs,v_stops)<>(0,0,0,0,0) then
   raise exception 'Inactive patient retained operational access.';
 end if;
end
$inactive_patient$;

select set_config('request.jwt.claim.sub','a1000000-0000-4000-8000-000000000004',true);
do $inactive_pharmacy$
declare v_quotes integer; v_items integer;
begin
 select count(*) into v_quotes from public.pharmacy_quotes;
 select count(*) into v_items from public.pharmacy_quote_items;
 if (v_quotes,v_items)<>(0,0) then raise exception 'Inactive pharmacy retained quote access.'; end if;
end
$inactive_pharmacy$;

select set_config('request.jwt.claim.sub','a1000000-0000-4000-8000-000000000003',true);
do $inactive_courier$
declare v_jobs integer; v_stops integer;
begin
 select count(*) into v_jobs from public.delivery_jobs;
 select count(*) into v_stops from public.delivery_stops;
 if (v_jobs,v_stops)<>(0,0) then raise exception 'Inactive courier retained delivery access.'; end if;
end
$inactive_courier$;

rollback;
