\\set ON_ERROR_STOP on
insert into auth.users(id,email)
values ('12000000-0000-4000-8000-000000000001','existing-patient@example.test');
insert into public.profiles(user_id,full_name,role,is_active)
values ('12000000-0000-4000-8000-000000000001','Existing Patient','patient',true);
insert into public.role_applications(user_id,requested_role,full_name,contact_email,phone)
values ('12000000-0000-4000-8000-000000000001','courier','Existing Patient','existing-patient@example.test','01000000004');

set role authenticated;
select set_config('request.jwt.claim.sub','20000000-0000-4000-8000-000000000001',false);
select set_config('request.jwt.claims','{"sub":"20000000-0000-4000-8000-000000000001","email":"admin@example.test","role":"authenticated"}',false);
update public.role_applications set status='reviewing',
 reviewed_by=(select id from public.profiles where user_id=auth.uid()),reviewed_at=now()
where user_id='12000000-0000-4000-8000-000000000001';
update public.role_applications set status='approved',
 courier_kind='platform',assigned_pharmacy_id=null,
 reviewed_by=(select id from public.profiles where user_id=auth.uid()),reviewed_at=now()
where user_id='12000000-0000-4000-8000-000000000001';
reset role;

set role service_role;
do $$
begin
 begin
  perform public.provision_approved_partner(
   (select id from public.role_applications where user_id='12000000-0000-4000-8000-000000000001'),
   (select id from public.profiles where user_id='20000000-0000-4000-8000-000000000001'),
   'provision-existing-profile-120001'
  );
  raise exception 'Expected existing profile conflict';
 exception when others then
  if sqlerrm = 'Expected existing profile conflict' then raise; end if;
 end;
end $$;
reset role;

do $$
begin
 if (select role from public.profiles where user_id='12000000-0000-4000-8000-000000000001') <> 'patient' then
  raise exception 'Existing patient role was modified';
 end if;
 if (select count(*) from public.profiles where user_id='12000000-0000-4000-8000-000000000001') <> 1 then
  raise exception 'Existing profile was duplicated';
 end if;
 if (select status from public.role_applications where user_id='12000000-0000-4000-8000-000000000001') <> 'approved' then
  raise exception 'Failed provisioning changed application status';
 end if;
end $$;
