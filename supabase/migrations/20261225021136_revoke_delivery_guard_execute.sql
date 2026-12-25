-- Trigger functions are invoked by PostgreSQL triggers, not by API callers.
-- Remove direct API execution from public-facing roles.
revoke all on function public.guard_delivery_job_requires_pharmacy_preparation() from public, anon, authenticated;
