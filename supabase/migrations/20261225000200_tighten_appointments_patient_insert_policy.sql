-- Defense in depth: even if INSERT is granted later, patients cannot place
-- their home address or GPS coordinates into an appointment row.
DROP POLICY IF EXISTS appointments_patient_create ON public.appointments;
CREATE POLICY appointments_patient_create
ON public.appointments
FOR INSERT
TO authenticated
WITH CHECK (
  status = 'pending'::public.appointment_status
  AND patient_id IN (
    SELECT p.id FROM public.profiles p
    WHERE p.user_id = (SELECT auth.uid())
      AND p.role = 'patient'::public.account_role
      AND p.is_active = true
  )
  AND patient_address_snapshot IS NULL
  AND patient_address_shared IS FALSE
  AND patient_location_latitude IS NULL
  AND patient_location_longitude IS NULL
  AND patient_location_shared IS FALSE
  AND patient_location_shared_at IS NULL
);
