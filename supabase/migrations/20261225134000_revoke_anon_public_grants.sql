-- Least-privilege hardening: the public API role has no RLS policies on public tables.
-- Remove its unused direct table and sequence grants. Authenticated and service_role grants are unchanged.
revoke all privileges on all tables in schema public from anon;
revoke all privileges on all sequences in schema public from anon;
