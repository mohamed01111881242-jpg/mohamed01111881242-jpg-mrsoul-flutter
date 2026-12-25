\set ON_ERROR_STOP on
insert into auth.users(id,email) values
 ('10000000-0000-4000-8000-000000000001','courier@example.test'),
 ('10000000-0000-4000-8000-000000000002','other@example.test'),
 ('20000000-0000-4000-8000-000000000001','admin@example.test');
insert into public.profiles(user_id,full_name,role,is_active) values
 ('20000000-0000-4000-8000-000000000001','Test Admin','admin',true);
insert into public.pharmacies(id,profile_id,name,address,area,license_number,is_active,is_verified,delivery_available) values
 ('30000000-0000-4000-8000-000000000001',
  (select id from public.profiles where user_id='20000000-0000-4000-8000-000000000001'),
  'Test Pharmacy','Test Street 1','العبور','LIC-0001',true,true,true);
set role authenticated;
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000001',false);
select set_config('request.jwt.claims','{"sub":"10000000-0000-4000-8000-000000000001","email":"courier@example.test","role":"authenticated"}',false);
insert into public.role_applications(user_id,requested_role,full_name,contact_email,phone)
values ('10000000-0000-4000-8000-000000000001','courier','Test Courier','courier@example.test','01000000000');
reset role;
set role authenticated;
select set_config('request.jwt.claim.sub','20000000-0000-4000-8000-000000000001',false);
select set_config('request.jwt.claims','{"sub":"20000000-0000-4000-8000-000000000001","email":"admin@example.test","role":"authenticated"}',false);
update public.role_applications set status='reviewing',reviewed_by=(select id from public.profiles where user_id=auth.uid()),reviewed_at=now()
where user_id='10000000-0000-4000-8000-000000000001';
update public.role_applications set status='approved',courier_kind='pharmacy',assigned_pharmacy_id='30000000-0000-4000-8000-000000000001',reviewed_by=(select id from public.profiles where user_id=auth.uid()),reviewed_at=now()
where user_id='10000000-0000-4000-8000-000000000001';
reset role;
do $$ begin
 if (select count(*) from public.partner_provisioning_events where action='approve' and outcome='succeeded') <> 1 then raise exception 'Expected one approval audit event'; end if;
end $$;
set role service_role;
select set_config('request.jwt.claim.sub','',false);
select set_config('request.jwt.claims','{"role":"service_role"}',false);
select public.provision_approved_partner(
 (select id from public.role_applications where user_id='10000000-0000-4000-8000-000000000001'),
 (select id from public.profiles where user_id='20000000-0000-4000-8000-000000000001'),
 'provision:10000000-0000-4000-8000-000000000001'
);
select public.provision_approved_partner(
 (select id from public.role_applications where user_id='10000000-0000-4000-8000-000000000001'),
 (select id from public.profiles where user_id='20000000-0000-4000-8000-000000000001'),
 'provision:10000000-0000-4000-8000-000000000001'
);
reset role;
do $$ begin
 if (select status from public.role_applications where user_id='10000000-0000-4000-8000-000000000001') <> 'provisioned' then raise exception 'Service role provisioning failed'; end if;
 if (select count(*) from public.partner_provisioning_events where action='approve') <> 1 then raise exception 'Approval audit unexpectedly changed'; end if;
 if (select count(*) from public.profiles where user_id='10000000-0000-4000-8000-000000000001' and role='courier') <> 1 then raise exception 'Courier profile duplicated or missing'; end if;
 if (select count(*) from public.pharmacy_couriers pc join public.profiles p on p.id=pc.profile_id where p.user_id='10000000-0000-4000-8000-000000000001' and pc.pharmacy_id='30000000-0000-4000-8000-000000000001') <> 1 then raise exception 'Pharmacy courier affiliation missing or duplicated'; end if;
 if (select count(*) from public.partner_provisioning_events where action='provision' and outcome='succeeded') <> 1 then raise exception 'Provisioning success audit must be written once'; end if;
end $$;
