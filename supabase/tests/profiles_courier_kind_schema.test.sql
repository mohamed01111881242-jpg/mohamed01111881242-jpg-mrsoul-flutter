-- The profile courier_kind field is required by courier dispatch and provisioning.
DO $$
DECLARE
  kind_type text;
  kind_nullable text;
  kind_default text;
  check_definition text;
BEGIN
  SELECT data_type,is_nullable,column_default
  INTO kind_type,kind_nullable,kind_default
  FROM information_schema.columns
  WHERE table_schema='public' AND table_name='profiles'
    AND column_name='courier_kind';

  IF kind_type IS DISTINCT FROM 'text'
     OR kind_nullable IS DISTINCT FROM 'NO'
     OR kind_default IS NULL
     OR kind_default NOT LIKE '%platform%' THEN
    RAISE EXCEPTION 'FAIL: profiles.courier_kind must be non-null text defaulting to platform';
  END IF;

  SELECT pg_get_constraintdef(oid) INTO check_definition
  FROM pg_constraint
  WHERE conrelid='public.profiles'::regclass
    AND conname='profiles_courier_kind_check';

  IF check_definition IS NULL
     OR check_definition NOT LIKE '%platform%'
     OR check_definition NOT LIKE '%pharmacy%' THEN
    RAISE EXCEPTION 'FAIL: profiles.courier_kind must allow only platform or pharmacy';
  END IF;
END $$;
