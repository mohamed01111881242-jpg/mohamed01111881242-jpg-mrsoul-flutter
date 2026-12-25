\set ON_ERROR_STOP on
insert into auth.users(id,email) values
 ('11000000-0000-4000-8000-000000000001','doctor@example.test'),
 ('11000000-0000-4000-8000-000000000002','pharmacy@example.test'),
 ('11000000-0000-4000-8000-000000000003','diagnostic@example.test');
insert into public.medical_specialties(id,is_active)
values ('41000000-0000-4000-8000-000000000001',true);

insert into public.role_applications(
 user_id,requested_role,full_name,contact_email,phone,area,
 requested_specialty_ids,organization_name,facility_address,
 pharmacy_license_number,facility_type,facility_license_number
) values
 ('11000000-0000-4000-8000-000000000001','doctor','Test Doctor','doctor@example.test','01000000001','العبور',
  array['41000000-0000-4000-8000-000000000001'::uuid],null,null,null,null,null),
 ('11000000-0000-4000-8000-000000000002','pharmacy','Test Pharmacist','pharmacy@example.test','01000000002','العبور',
  '{}'::uuid[],'Test Pharmacy Two','Test Pharmacy Address','PHARM-002',null,null),
 ('11000000-0000-4000-8000-000000000003','diagnostic_center','Test Center Owner','diagnostic@example.test','01000000003','العبور',
  '{}'::uuid[],'Test Diagnostic Center','Test Diagnostic Address',null,'laboratory','DIAG-003');

set role authenticated;
select set_config('request.jwt.claim.sub','20000000-0000-4000-8000-000000000001',false);
select set_config('request.jwt.claims','{"sub":"20000000-0000-4000-8000-000000000001","email":"admin@example.test","role":"authenticated"}',false);
update public.role_applications
set status='reviewing',reviewed_by=(select id from public.profiles where user_id=auth.uid()),reviewed_at=now()
where user_id in (
 '11000000-0000-4000-8000-000000000001',
 '11000000-0000-4000-8000-000000000002',
 '11000000-0000-4000-8000-000000000003'
);
update public.role_applications
set status='approved',reviewed_by=(select id from public.profiles where user_id=auth.uid()),reviewed_at=now()
where user_id in (
 '11000000-0000-4000-8000-000000000001',
 '11000000-0000-4000-8000-000000000002',
 '11000000-0000-4000-8000-000000000003'
);
reset role;

set role service_role;
select set_config('request.jwt.claims','{"role":"service_role"}',false);
select public.provision_approved_partner(
 (select id from public.role_applications where user_id='11000000-0000-4000-8000-000000000001'),
 (select id from public.profiles where user_id='20000000-0000-4000-8000-000000000001'),
 'provision-doctor-1100000000000001'
);
select public.provision_approved_partner(
 (select id from public.role_applications where user_id='11000000-0000-4000-8000-000000000002'),
 (select id from public.profiles where user_id='20000000-0000-4000-8000-000000000001'),
 'provision-pharmacy-1100000000000002'
);
select public.provision_approved_partner(
 (select id from public.role_applications where user_id='11000000-0000-4000-8000-000000000003'),
 (select id from public.profiles where user_id='20000000-0000-4000-8000-000000000001'),
 'provision-diagnostic-1100000000000003'
);
reset role;

do $$
declare doctor_id uuid; pharmacy_profile_id uuid; diagnostic_profile_id uuid;
begin
 select id into doctor_id from public.profiles where user_id='11000000-0000-4000-8000-000000000001' and role='doctor' and not is_active;
 if doctor_id is null then raise exception 'Doctor profile missing, active, or wrong role'; end if;
 if (select count(*) from public.doctor_specialties where doctor_profile_id=doctor_id and specialty_id='41000000-0000-4000-8000-000000000001' and is_primary and is_active) <> 1 then raise exception 'Doctor specialty link missing'; end if;

 select id into pharmacy_profile_id from public.profiles where user_id='11000000-0000-4000-8000-000000000002' and role='pharmacy' and not is_active;
 if pharmacy_profile_id is null then raise exception 'Pharmacy profile missing, active, or wrong role'; end if;
 if (select count(*) from public.pharmacies where profile_id=pharmacy_profile_id and license_number='PHARM-002' and not is_active and not is_verified and not delivery_available) <> 1 then raise exception 'Pharmacy facility was not safely provisioned'; end if;

 select id into diagnostic_profile_id from public.profiles where user_id='11000000-0000-4000-8000-000000000003' and role='diagnostic_center' and not is_active;
 if diagnostic_profile_id is null then raise exception 'Diagnostic center profile missing, active, or wrong role'; end if;
 if (select count(*) from public.diagnostic_centers where owner_profile_id=diagnostic_profile_id and license_number='DIAG-003' and center_type='laboratory' and not is_active and not is_verified) <> 1 then raise exception 'Diagnostic facility was not safely provisioned'; end if;

 if (select count(*) from public.partner_provisioning_events where action='provision' and outcome='succeeded' and details->>'role' in ('doctor','pharmacy','diagnostic_center')) <> 3 then raise exception 'Expected three provisioning success audit events'; end if;
end $$;
