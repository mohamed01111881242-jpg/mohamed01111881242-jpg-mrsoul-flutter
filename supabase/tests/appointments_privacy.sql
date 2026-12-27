-- Manual regression test for appointment privacy hardening.
-- Run in the Supabase SQL editor using a role allowed to SET ROLE.
-- The transaction always rolls back and does not create persistent test data.

BEGIN;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000099',true);

DO $$
DECLARE
  blocked boolean := false;
BEGIN
  -- Doctor UI's approved projection (appointment details + clinic address).
  PERFORM a.id, a.starts_at, a.status, a.price_piasters,
          c.name, c.address, c.area, c.latitude, c.longitude
  FROM public.appointments a
  JOIN public.clinics c ON c.id = a.clinic_id
  WHERE a.doctor_id = '00000000-0000-0000-0000-000000000002'
  LIMIT 0;

  -- Patient address and GPS must not be selectable by authenticated users.
  BEGIN
    EXECUTE 'SELECT patient_address_snapshot FROM public.appointments LIMIT 0';
  EXCEPTION WHEN insufficient_privilege THEN blocked := true;
  END;
  IF NOT blocked THEN RAISE EXCEPTION 'FAIL: patient address column is readable'; END IF;

  blocked := false;
  BEGIN
    EXECUTE 'SELECT patient_location_latitude FROM public.appointments LIMIT 0';
  EXCEPTION WHEN insufficient_privilege THEN blocked := true;
  END;
  IF NOT blocked THEN RAISE EXCEPTION 'FAIL: patient GPS column is readable'; END IF;

  -- Direct REST-style INSERT must fail before any row can be created.
  blocked := false;
  BEGIN
    EXECUTE $sql$INSERT INTO public.appointments
      (patient_id,doctor_id,clinic_id,starts_at,status,price_piasters,
       patient_address_snapshot,patient_address_shared,
       patient_location_latitude,patient_location_longitude,
       patient_location_shared)
      VALUES ('00000000-0000-0000-0000-000000000001',
              '00000000-0000-0000-0000-000000000002',
              '00000000-0000-0000-0000-000000000003',
              now(),'pending',1000,'{"street":"synthetic-test"}',true,30,31,true)$sql$;
  EXCEPTION WHEN insufficient_privilege THEN blocked := true;
  END;
  IF NOT blocked THEN RAISE EXCEPTION 'FAIL: direct appointment INSERT is allowed'; END IF;

  -- The booking RPC is service-role-only; browser clients must not call it directly.
  IF has_function_privilege(
    'authenticated',
    'public.create_patient_appointment(uuid,timestamptz,jsonb,boolean,boolean,numeric,numeric)',
    'EXECUTE'
  ) THEN
    RAISE EXCEPTION 'FAIL: authenticated users can execute the privileged booking RPC directly';
  END IF;
  IF has_function_privilege(
    'anon',
    'public.create_patient_appointment(uuid,timestamptz,jsonb,boolean,boolean,numeric,numeric)',
    'EXECUTE'
  ) THEN
    RAISE EXCEPTION 'FAIL: anonymous users can execute the privileged booking RPC';
  END IF;
  IF NOT has_function_privilege(
    'authenticated',
    'public.create_patient_appointment_with_difficulty(uuid,timestamptz,jsonb,boolean,boolean,numeric,numeric,text)',
    'EXECUTE'
  ) THEN
    RAISE EXCEPTION 'FAIL: authenticated patient cannot execute the validated difficulty-aware booking RPC';
  END IF;
  IF NOT has_function_privilege(
    'service_role',
    'public.create_patient_appointment(uuid,timestamptz,jsonb,boolean,boolean,numeric,numeric)',
    'EXECUTE'
  ) THEN
    RAISE EXCEPTION 'FAIL: service role cannot execute the internal booking RPC';
  END IF;
END $$;

ROLLBACK;
