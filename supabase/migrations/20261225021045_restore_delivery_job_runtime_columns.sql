-- Restore delivery-job lifecycle / proof fields present in production but
-- omitted from the recorded base-table migration. This must precede the
-- courier dispatch and completion RPC migrations.
alter table public.delivery_jobs
  add column if not exists pickup_started_at timestamptz,
  add column if not exists gps_started_at timestamptz,
  add column if not exists proof_of_delivery_path text,
  add column if not exists recipient_name text,
  add column if not exists recipient_confirmation text,
  add column if not exists failure_reason text;
