
create index if not exists courier_debt_payments_received_by_idx on public.courier_debt_payments (received_by);
create index if not exists courier_ledger_created_by_idx on public.courier_ledger (created_by);
create index if not exists courier_ledger_delivery_job_id_idx on public.courier_ledger (delivery_job_id);
create index if not exists delivery_stops_pharmacy_id_idx on public.delivery_stops (pharmacy_id);
create index if not exists pharmacy_orders_prescription_id_idx on public.pharmacy_orders (prescription_id);
create index if not exists pharmacy_quote_items_prescription_item_id_idx on public.pharmacy_quote_items (prescription_item_id);
create index if not exists pharmacy_quotes_pharmacy_id_idx on public.pharmacy_quotes (pharmacy_id);
create index if not exists prescriptions_doctor_id_idx on public.prescriptions (doctor_id);
