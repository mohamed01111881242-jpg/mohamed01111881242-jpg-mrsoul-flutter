-- Courier stop visibility must not depend on pharmacy_orders SELECT access.
-- Couriers are allowed to see their assigned delivery_jobs, but pharmacy_orders
-- are intentionally patient/admin scoped. Keep patient and courier paths separate.

drop policy if exists delivery_stops_read_related on public.delivery_stops;

create policy delivery_stops_read_related
on public.delivery_stops
for select to authenticated
using (
  exists (
    select 1
    from public.delivery_jobs j
    join public.pharmacy_orders o on o.id=j.order_id
    where j.id=delivery_stops.delivery_job_id
      and o.patient_id=(select private.active_profile_id_for_role('patient'::public.account_role))
  )
  or exists (
    select 1
    from public.delivery_jobs j
    where j.id=delivery_stops.delivery_job_id
      and j.courier_profile_id=(select private.active_profile_id_for_role('courier'::public.account_role))
  )
);
