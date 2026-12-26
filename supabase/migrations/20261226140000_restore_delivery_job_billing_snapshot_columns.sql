-- Restore columns consumed by courier dispatch and the server-side start RPC.
-- The base schema and the earlier runtime-column reconciliation omitted these
-- fields even though dispatch writes them and courier_start_delivery_server
-- reads settings_snapshot with JSON operators.
--
-- Keep settings_snapshot nullable for historical rows: manufacturing a snapshot
-- from today's settings would falsify the terms originally attached to an old
-- delivery. The start RPC intentionally fails closed when a job has no complete
-- snapshot. New jobs receive a complete snapshot from admin_dispatch_pharmacy_order.
alter table public.delivery_jobs
  add column if not exists billing_distance_source text not null default 'map',
  add column if not exists settings_snapshot jsonb;

comment on column public.delivery_jobs.billing_distance_source is
  'Source used for delivery fee calculation; current dispatch records map distance.';
comment on column public.delivery_jobs.settings_snapshot is
  'Immutable delivery settings captured at dispatch; null on legacy rows without a trustworthy historical snapshot.';
