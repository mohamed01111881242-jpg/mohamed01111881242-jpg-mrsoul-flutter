-- Ensure private file reads follow active participant metadata and never
-- fall back to uploader ownership alone.
DO $$
DECLARE
  shared_qual text;
  proof_qual text;
  bucket_public boolean;
BEGIN
  SELECT public INTO bucket_public
  FROM storage.buckets
  WHERE id='mawedak-private-files';
  IF bucket_public IS DISTINCT FROM false THEN
    RAISE EXCEPTION 'FAIL: medical storage bucket must remain private';
  END IF;

  IF EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname='storage' AND tablename='objects'
      AND policyname='mawedak_private_read_own_files'
  ) THEN
    RAISE EXCEPTION 'FAIL: uploader-only read policy remains and bypasses active-party checks';
  END IF;

  SELECT qual INTO shared_qual
  FROM pg_policies
  WHERE schemaname='storage' AND tablename='objects'
    AND policyname='mawedak_private_read_shared_attachments'
    AND cmd='SELECT';
  IF shared_qual IS NULL OR shared_qual NOT ILIKE '%workflow_attachments%' THEN
    RAISE EXCEPTION 'FAIL: shared attachment read policy must delegate to workflow_attachments RLS';
  END IF;

  SELECT qual INTO proof_qual
  FROM pg_policies
  WHERE schemaname='storage' AND tablename='objects'
    AND policyname='delivery_proof_read_related'
    AND cmd='SELECT';
  IF proof_qual IS NULL
     OR proof_qual NOT ILIKE '%is_active_admin%'
     OR proof_qual NOT ILIKE '%is_active%'
     OR proof_qual NOT ILIKE '%patient%'
     OR proof_qual NOT ILIKE '%courier%' THEN
    RAISE EXCEPTION 'FAIL: delivery proof policy must check active patient/courier roles and admin';
  END IF;
END $$;
