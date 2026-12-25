\set ON_ERROR_STOP on
set role authenticated;
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000002',false);
select set_config('request.jwt.claims','{"sub":"10000000-0000-4000-8000-000000000002","email":"other@example.test","role":"authenticated"}',false);
insert into public.role_applications(user_id,requested_role,full_name,contact_email,phone,status,courier_kind)
values ('10000000-0000-4000-8000-000000000002','courier','Other User','other@example.test','01000000001','approved','platform');
