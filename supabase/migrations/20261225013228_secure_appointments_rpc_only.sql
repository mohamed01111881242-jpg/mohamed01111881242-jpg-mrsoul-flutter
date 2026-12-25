-- Appointment rows may be read by authorized participants, but all writes must pass through validated RPCs.
-- This prevents direct REST inserts/updates from injecting patient address or GPS fields.
REVOKE ALL PRIVILEGES ON TABLE public.appointments FROM PUBLIC, anon, authenticated;
GRANT SELECT ON TABLE public.appointments TO authenticated;