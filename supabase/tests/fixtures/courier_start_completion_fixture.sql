-- Synthetic fixture for start-vs-completion concurrency.
-- Run after courier_start_start_fixture.sql in the disposable local database only.
begin;

delete from public.courier_debt_payments
where courier_profile_id='a2000000-0000-4000-8000-000000000003';
delete from public.courier_ledger
where courier_profile_id='a2000000-0000-4000-8000-000000000003';

update public.delivery_jobs
set status='assigned'::public.delivery_status,
    billing_distance_km=0,gps_distance_km=null,delivery_fee_piasters=0,
    courier_share_piasters=0,platform_share_piasters=0,cash_collected=false,
    courier_start_latitude=null,courier_start_longitude=null,
    pickup_started_at=null,gps_started_at=null,delivered_at=null,
    recipient_name=null,recipient_confirmation=null,proof_of_delivery_path=null
where id in (
 'a8000000-0000-4000-8000-000000000001',
 'a8000000-0000-4000-8000-000000000002'
);

-- Job A is a valid in-progress delivery with its 150-piaster platform share reserved.
update public.delivery_jobs
set status='in_progress'::public.delivery_status,
    billing_distance_km=1,delivery_fee_piasters=1000,
    courier_share_piasters=850,platform_share_piasters=150,
    courier_start_latitude=30.2280,courier_start_longitude=31.4590,
    pickup_started_at=now(),gps_started_at=null
where id='a8000000-0000-4000-8000-000000000001';

update public.delivery_stops
set picked_up_at=now()
where delivery_job_id='a8000000-0000-4000-8000-000000000001';

-- The completion RPC validates ownership of an object path. This is metadata-only synthetic evidence.
insert into storage.objects(bucket_id,name,owner_id,metadata)
select
 'mawedak-private-files',
 'a1000000-0000-4000-8000-000000000003/delivery-proof/synthetic-completion.jpg',
 'a1000000-0000-4000-8000-000000000003',
 '{"mimetype":"image/jpeg","size":128}'::jsonb
where not exists (
  select 1 from storage.objects
  where bucket_id='mawedak-private-files'
    and name='a1000000-0000-4000-8000-000000000003/delivery-proof/synthetic-completion.jpg'
);

commit;
