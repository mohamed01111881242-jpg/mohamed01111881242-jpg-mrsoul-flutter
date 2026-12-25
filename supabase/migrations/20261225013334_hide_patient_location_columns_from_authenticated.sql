-- Do not expose patient address/GPS columns to any authenticated client,
-- including doctors. Keep only the appointment fields required by current UI.
REVOKE SELECT ON TABLE public.appointments FROM authenticated;
GRANT SELECT (
  id,
  patient_id,
  doctor_id,
  clinic_id,
  starts_at,
  status,
  price_piasters,
  created_at,
  follow_up_at,
  follow_up_note
) ON TABLE public.appointments TO authenticated;
