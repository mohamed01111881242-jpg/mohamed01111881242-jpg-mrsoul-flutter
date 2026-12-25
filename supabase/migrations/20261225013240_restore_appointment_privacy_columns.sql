-- Record appointment privacy columns that exist in production but were
-- absent from the historical migration statements. These fields are deliberately
-- not granted to authenticated users; patient-facing writes use validated RPCs.
alter table public.appointments
  add column if not exists follow_up_at timestamptz,
  add column if not exists follow_up_note text,
  add column if not exists patient_address_snapshot jsonb,
  add column if not exists patient_address_shared boolean not null default false,
  add column if not exists patient_location_latitude numeric,
  add column if not exists patient_location_longitude numeric,
  add column if not exists patient_location_shared boolean not null default false,
  add column if not exists patient_location_shared_at timestamptz;

do $$
begin
  if not exists (select 1 from pg_constraint where conrelid='public.appointments'::regclass and conname='appointments_patient_address_share_check') then
    alter table public.appointments add constraint appointments_patient_address_share_check
      check (patient_address_shared or patient_address_snapshot is null);
  end if;
  if not exists (select 1 from pg_constraint where conrelid='public.appointments'::regclass and conname='appointments_patient_location_pair_check') then
    alter table public.appointments add constraint appointments_patient_location_pair_check
      check ((patient_location_latitude is null) = (patient_location_longitude is null));
  end if;
  if not exists (select 1 from pg_constraint where conrelid='public.appointments'::regclass and conname='appointments_patient_latitude_range') then
    alter table public.appointments add constraint appointments_patient_latitude_range
      check (patient_location_latitude is null or patient_location_latitude between -90 and 90);
  end if;
  if not exists (select 1 from pg_constraint where conrelid='public.appointments'::regclass and conname='appointments_patient_longitude_range') then
    alter table public.appointments add constraint appointments_patient_longitude_range
      check (patient_location_longitude is null or patient_location_longitude between -180 and 180);
  end if;
  if not exists (select 1 from pg_constraint where conrelid='public.appointments'::regclass and conname='appointments_patient_location_share_check') then
    alter table public.appointments add constraint appointments_patient_location_share_check
      check (patient_location_shared or (patient_location_latitude is null and patient_location_longitude is null));
  end if;
end
$$;
