\set ON_ERROR_STOP on
insert into auth.users(id,email)
values ('13000000-0000-4000-8000-000000000001','courier-review@example.test');
insert into public.role_applications(user_id,requested_role,full_name,contact_email,phone)
values ('13000000-0000-4000-8000-000000000001','courier','Courier Review Test','courier-review@example.test','01000000005');

set role authenticated;
select set_config('request.jwt.claim.sub','20000000-0000-4000-8000-000000000001',false);
select set_config('request.jwt.claims','{"sub":"20000000-0000-4000-8000-000000000001","email":"admin@example.test","role":"authenticated"}',false);
-- A courier request must be reviewable before the admin has chosen its operational type.
update public.role_applications
set status='reviewing', reviewed_by=(select id from public.profiles where user_id=auth.uid()), reviewed_at=now()
where user_id='13000000-0000-4000-8000-000000000001';
-- Approval without a courier type must fail closed.
do $$
begin
 begin
  update public.role_applications
  set status='approved', reviewed_by=(select id from public.profiles where user_id=auth.uid()), reviewed_at=now()
  where user_id='13000000-0000-4000-8000-000000000001';
  raise exception 'Expected courier approval without kind to fail';
 exception when others then
  if sqlerrm = 'Expected courier approval without kind to fail' then raise; end if;
 end;
end $$;
-- Explicit platform assignment allows approval.
update public.role_applications
set status='approved', courier_kind='platform', assigned_pharmacy_id=null,
 reviewed_by=(select id from public.profiles where user_id=auth.uid()), reviewed_at=now()
where user_id='13000000-0000-4000-8000-000000000001';
reset role;
do $$
begin
 if (select status from public.role_applications where user_id='13000000-0000-4000-8000-000000000001') <> 'approved' then
  raise exception 'Courier application was not approved after explicit type selection';
 end if;
 if (select courier_kind from public.role_applications where user_id='13000000-0000-4000-8000-000000000001') <> 'platform' then
  raise exception 'Courier type was not persisted';
 end if;
end $$;
