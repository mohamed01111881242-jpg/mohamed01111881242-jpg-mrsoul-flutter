-- Verify the profiles admin policy delegates to the hardened SECURITY DEFINER helper.
DO $$
DECLARE
  policy_qual text;
  helper_is_definer boolean;
BEGIN
  SELECT qual INTO policy_qual
  FROM pg_policies
  WHERE schemaname='public'
    AND tablename='profiles'
    AND policyname='profiles_admin_read_all'
    AND cmd='SELECT';

  IF policy_qual IS NULL OR policy_qual NOT ILIKE '%private.is_active_admin%' THEN
    RAISE EXCEPTION 'FAIL: profiles admin read policy does not use private.is_active_admin()';
  END IF;
  IF policy_qual ILIKE '%from profiles%' THEN
    RAISE EXCEPTION 'FAIL: profiles admin read policy directly queries profiles and can recurse';
  END IF;

  SELECT prosecdef INTO helper_is_definer
  FROM pg_proc p
  JOIN pg_namespace n ON n.oid=p.pronamespace
  WHERE n.nspname='private' AND p.proname='is_active_admin';

  IF helper_is_definer IS DISTINCT FROM true THEN
    RAISE EXCEPTION 'FAIL: private.is_active_admin() must remain SECURITY DEFINER';
  END IF;
END $$;
