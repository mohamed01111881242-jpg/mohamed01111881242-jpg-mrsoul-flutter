-- Keep appointment reads available to authorized participants, but route all writes
-- through validated SECURITY DEFINER RPCs that enforce auth.uid() and booking rules.
REVOKE ALL PRIVILEGES ON TABLE public.appointments FROM PUBLIC, anon, authenticated;
GRANT SELECT ON TABLE public.appointments TO authenticated;
