\set ON_ERROR_STOP on
set role authenticated;
select set_config('request.jwt.claim.sub','20000000-0000-4000-8000-000000000001',false);
select set_config('request.jwt.claims','{"sub":"20000000-0000-4000-8000-000000000001","email":"admin@example.test","role":"authenticated"}',false);
update public.role_applications set assigned_pharmacy_id=null where user_id='10000000-0000-4000-8000-000000000001';
