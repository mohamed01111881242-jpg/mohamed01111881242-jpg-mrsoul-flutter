-- Synthetic fixture for start-vs-admin-debt-collection concurrency.
-- Run after courier_start_start_fixture.sql in the disposable local database only.
begin;

insert into auth.users (id,aud,role,email,encrypted_password,email_confirmed_at,raw_app_meta_data,raw_user_meta_data,created_at,updated_at)
values ('a1000000-0000-4000-8000-000000000005','authenticated','authenticated','fixture-admin@mawaedak.test','',now(),'{}'::jsonb,'{}'::jsonb,now(),now())
on conflict (id) do nothing;

insert into public.profiles (id,user_id,full_name,role,area,is_active,courier_kind)
values ('a2000000-0000-4000-8000-000000000005','a1000000-0000-4000-8000-000000000005','Fixture Admin','admin','العبور',true,'platform')
on conflict (id) do nothing;

-- Reset only this synthetic courier fixture after the preceding start/start test.
update public.delivery_jobs
set status='assigned'::public.delivery_status,
    billing_distance_km=0,delivery_fee_piasters=0,courier_share_piasters=0,
    platform_share_piasters=0,courier_start_latitude=null,courier_start_longitude=null,
    pickup_started_at=null,gps_started_at=null
where id in (
 'a8000000-0000-4000-8000-000000000001',
 'a8000000-0000-4000-8000-000000000002'
);

delete from public.courier_debt_payments
where courier_profile_id='a2000000-0000-4000-8000-000000000003';
delete from public.courier_ledger
where courier_profile_id='a2000000-0000-4000-8000-000000000003';

-- Initial debt is 100 piasters; starting a 1 km route reserves 150 piasters.
-- The shared limit is 200, so start and collection must serialize on the same courier row.
insert into public.courier_ledger(courier_profile_id,entry_type,amount_piasters,note,created_by)
values ('a2000000-0000-4000-8000-000000000003','platform_fee'::public.ledger_entry_type,100,
        'Synthetic initial debt for concurrency test','a1000000-0000-4000-8000-000000000005');

commit;
