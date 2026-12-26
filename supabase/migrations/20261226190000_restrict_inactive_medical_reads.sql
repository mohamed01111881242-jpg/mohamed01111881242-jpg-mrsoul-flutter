-- Revoke sensitive medical and delivery-event reads from deactivated accounts.
-- A still-valid JWT must not preserve access after the profile is disabled.
drop policy if exists prescriptions_read_parties on public.prescriptions;
create policy prescriptions_read_parties
on public.prescriptions
for select to authenticated
using (
  patient_id in (
    select p.id from public.profiles p
    where p.user_id=(select auth.uid())
      and p.role='patient'::public.account_role
      and p.is_active=true
  )
  or doctor_id in (
    select p.id from public.profiles p
    where p.user_id=(select auth.uid())
      and p.role='doctor'::public.account_role
      and p.is_active=true
  )
);

drop policy if exists prescription_items_read_parties on public.prescription_items;
create policy prescription_items_read_parties
on public.prescription_items
for select to authenticated
using (
  exists (
    select 1
    from public.prescriptions pr
    where pr.id=prescription_items.prescription_id
      and (
        pr.patient_id in (
          select p.id from public.profiles p
          where p.user_id=(select auth.uid())
            and p.role='patient'::public.account_role
            and p.is_active=true
        )
        or pr.doctor_id in (
          select p.id from public.profiles p
          where p.user_id=(select auth.uid())
            and p.role='doctor'::public.account_role
            and p.is_active=true
        )
      )
  )
);


-- Some historical/reconciliation environments do not contain the optional
-- delivery event table. Apply the stricter policy only where the table exists.
do $migration$
begin
  if to_regclass('public.delivery_job_events') is not null then
    execute 'drop policy if exists delivery_events_read_parties on public.delivery_job_events';
    execute $policy$
      create policy delivery_events_read_parties
      on public.delivery_job_events
      for select to authenticated
      using (
        private.is_active_admin()
        or actor_profile_id in (
          select p.id
          from public.profiles p
          where p.user_id = (select auth.uid())
            and p.is_active = true
        )
        or exists (
          select 1
          from public.delivery_jobs j
          join public.pharmacy_orders o on o.id = j.order_id
          join public.profiles patient on patient.id = o.patient_id
          where j.id = delivery_job_events.delivery_job_id
            and patient.user_id = (select auth.uid())
            and patient.role = 'patient'::public.account_role
            and patient.is_active = true
        )
        or exists (
          select 1
          from public.delivery_jobs j
          join public.profiles courier on courier.id = j.courier_profile_id
          where j.id = delivery_job_events.delivery_job_id
            and courier.user_id = (select auth.uid())
            and courier.role = 'courier'::public.account_role
            and courier.is_active = true
        )
      )
    $policy$;
  end if;
end
$migration$;
