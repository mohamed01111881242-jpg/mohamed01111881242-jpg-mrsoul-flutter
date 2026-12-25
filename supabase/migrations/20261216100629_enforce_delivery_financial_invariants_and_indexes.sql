
ALTER TABLE public.delivery_settings
  ADD CONSTRAINT delivery_settings_share_sum_100
  CHECK (courier_share_percent + platform_share_percent = 100);

ALTER TABLE public.delivery_jobs
  ADD CONSTRAINT delivery_jobs_share_sum_100
  CHECK (courier_share_percent + platform_share_percent = 100),
  ADD CONSTRAINT delivery_jobs_fee_split_matches
  CHECK (courier_share_piasters + platform_share_piasters = delivery_fee_piasters);

CREATE UNIQUE INDEX IF NOT EXISTS delivery_stops_job_stop_order_uidx
  ON public.delivery_stops (delivery_job_id, stop_order);

CREATE UNIQUE INDEX IF NOT EXISTS pharmacy_quotes_order_pharmacy_uidx
  ON public.pharmacy_quotes (order_id, pharmacy_id);

CREATE INDEX IF NOT EXISTS appointments_doctor_start_idx
  ON public.appointments (doctor_id, starts_at);

CREATE INDEX IF NOT EXISTS appointments_patient_start_idx
  ON public.appointments (patient_id, starts_at);

CREATE INDEX IF NOT EXISTS pharmacy_orders_patient_created_idx
  ON public.pharmacy_orders (patient_id, created_at DESC);

CREATE INDEX IF NOT EXISTS delivery_jobs_courier_status_idx
  ON public.delivery_jobs (courier_profile_id, status);

