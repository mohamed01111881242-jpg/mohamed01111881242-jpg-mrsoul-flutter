-- Manual regression test for appointment privacy hardening.
-- Run in the Supabase SQL editor using a role allowed to SET ROLE.
-- The transaction always rolls back and does not create persistent test data.

BEGIN;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000099',true);

DO $$
DECLARE
  blocked boolean := false;
  profile_admin_policy text;
BEGIN
  -- Admin profile access must use the SECURITY DEFINER helper, not a direct
  -- self-query against profiles (which causes infinite RLS recursion).
  SELECT qual INTO profile_admin_policy
  FROM pg_policies
  WHERE schemaname = 'public'
    AND tablename = 'profiles'
    AND policyname = 'profiles_admin_read_all';

  IF profile_admin_policy IS NULL
     OR profile_admin_policy NOT ILIKE '%private.is_active_admin%'
     OR profile_admin_policy ILIKE '%public.profiles%' THEN
    RAISE EXCEPTION 'FAIL: profiles admin policy must use private.is_active_admin() without self-query recursion';
  END IF;

  -- Doctor UI's approved projection (appointment details + clinic address).
  PERFORM a.id, a.starts_at, a.status, a.price_piasters,
          c.name, c.address, c.area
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

  -- A caller without an active patient profile cannot use the booking RPC.
  blocked := false;
  BEGIN
    PERFORM * FROM public.create_patient_appointment(
      '00000000-0000-0000-0000-000000000003', now(), NULL, false, false, NULL, NULL
    );
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE 'يجب تسجيل الدخول بحساب مريض نشط%' THEN
      blocked := true;
    ELSE
      RAISE;
    END IF;
  END;
  IF NOT blocked THEN RAISE EXCEPTION 'FAIL: booking RPC accepted caller without active patient profile'; END IF;
END $$;

ROLLBACK;
