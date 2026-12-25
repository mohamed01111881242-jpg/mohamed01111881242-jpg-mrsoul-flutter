\set ON_ERROR_STOP on
-- Inject a duplicate audit idempotency key in the disposable database.
-- The approval update must fail and its status change must roll back atomically.
set role authenticated;
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000002',false);
select set_config('request.jwt.claims','{"sub":"10000000-0000-4000-8000-000000000002","email":"other@example.test","role":"authenticated"}',false);
insert into public.role_applications(user_id,requested_role,full_name,contact_email,phone)
values ('10000000-0000-4000-8000-000000000002','courier','Rollback Courier','other@example.test','01000000001');
reset role;

set role authenticated;
select set_config('request.jwt.claim.sub','20000000-0000-4000-8000-000000000001',false);
select set_config('request.jwt.claims','{"sub":"20000000-0000-4000-8000-000000000001","email":"admin@example.test","role":"authenticated"}',false);
update public.role_applications
set status='reviewing',
    reviewed_by=(select id from public.profiles where user_id=auth.uid()),
    reviewed_at='2026-12-26 12:00:00+00'
where user_id='10000000-0000-4000-8000-000000000002';
reset role;

-- Seed the exact key that the AFTER UPDATE audit trigger will attempt to write.
insert into public.partner_provisioning_events(
  application_id,applicant_user_id,actor_admin_profile_id,
  action,outcome,idempotency_key,details
)
select a.id,a.user_id,p.id,'approve','blocked',
       'approve:' || a.id::text || ':' || extract(epoch from a.reviewed_at)::bigint::text,
       '{"test_fault_injection":true}'::jsonb
from public.role_applications a
join public.profiles p on p.user_id='20000000-0000-4000-8000-000000000001'
where a.user_id='10000000-0000-4000-8000-000000000002';

set role authenticated;
select set_config('request.jwt.claim.sub','20000000-0000-4000-8000-000000000001',false);
select set_config('request.jwt.claims','{"sub":"20000000-0000-4000-8000-000000000001","email":"admin@example.test","role":"authenticated"}',false);
do $test$
declare
  failed_as_expected boolean := false;
begin
  begin
    update public.role_applications
    set status='approved',
        courier_kind='platform',
        reviewed_by=(select id from public.profiles where user_id=auth.uid()),
        reviewed_at='2026-12-26 12:00:00+00'
    where user_id='10000000-0000-4000-8000-000000000002';
  exception
    when unique_violation then
      failed_as_expected := true;
  end;

  if not failed_as_expected then
    raise exception 'Expected audit idempotency collision was not raised';
  end if;

  if (select status from public.role_applications
      where user_id='10000000-0000-4000-8000-000000000002') <> 'reviewing' then
    raise exception 'Approval status was not rolled back after audit failure';
  end if;
end
$test$;
reset role;

do $verify$
declare
  app_id uuid;
  expected_key text;
begin
  select id into app_id from public.role_applications
  where user_id='10000000-0000-4000-8000-000000000002';
  expected_key := 'approve:' || app_id::text || ':' ||
    extract(epoch from timestamptz '2026-12-26 12:00:00+00')::bigint::text;

  if (select count(*) from public.partner_provisioning_events
      where idempotency_key=expected_key) <> 1 then
    raise exception 'Fault-injection audit fixture changed or duplicate audit row was committed';
  end if;
end
$verify$;
