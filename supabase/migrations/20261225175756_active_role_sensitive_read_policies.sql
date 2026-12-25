-- Tighten sensitive read policies so a still-valid JWT from a deactivated account
-- cannot continue reading patient/pharmacy/courier operational records.
-- Courier financial history remains readable by the owning courier role even if deactivated.

drop policy if exists pharmacy_orders_read_patient on public.pharmacy_orders;
create policy pharmacy_orders_read_patient
on public.pharmacy_orders
for select to authenticated
using (
  patient_id in (
    select p.id from public.profiles p
    where p.user_id=(select auth.uid())
      and p.role='patient'::public.account_role
      and p.is_active=true
  )
);

drop policy if exists pharmacy_quotes_read_order_patient_or_pharmacy on public.pharmacy_quotes;
create policy pharmacy_quotes_read_order_patient_or_pharmacy
on public.pharmacy_quotes
for select to authenticated
using (
  exists (
    select 1 from public.pharmacy_orders o
    where o.id=pharmacy_quotes.order_id
      and o.patient_id in (
        select p.id from public.profiles p
        where p.user_id=(select auth.uid())
          and p.role='patient'::public.account_role
          and p.is_active=true
      )
  )
  or exists (
    select 1
    from public.pharmacies ph
    join public.profiles p on p.id=ph.profile_id
    where ph.id=pharmacy_quotes.pharmacy_id
      and p.user_id=(select auth.uid())
      and p.role='pharmacy'::public.account_role
      and p.is_active=true
      and ph.is_active=true
      and ph.is_verified=true
  )
);

drop policy if exists pharmacy_quote_items_read_related on public.pharmacy_quote_items;
create policy pharmacy_quote_items_read_related
on public.pharmacy_quote_items
for select to authenticated
using (
  exists (
    select 1
    from public.pharmacy_quotes q
    join public.pharmacy_orders o on o.id=q.order_id
    where q.id=pharmacy_quote_items.quote_id
      and o.patient_id in (
        select p.id from public.profiles p
        where p.user_id=(select auth.uid())
          and p.role='patient'::public.account_role
          and p.is_active=true
      )
  )
  or exists (
    select 1
    from public.pharmacy_quotes q
    join public.pharmacies ph on ph.id=q.pharmacy_id
    join public.profiles p on p.id=ph.profile_id
    where q.id=pharmacy_quote_items.quote_id
      and p.user_id=(select auth.uid())
      and p.role='pharmacy'::public.account_role
      and p.is_active=true
      and ph.is_active=true
      and ph.is_verified=true
  )
);

drop policy if exists delivery_jobs_read_parties on public.delivery_jobs;
create policy delivery_jobs_read_parties
on public.delivery_jobs
for select to authenticated
using (
  exists (
    select 1
    from public.pharmacy_orders o
    where o.id=delivery_jobs.order_id
      and o.patient_id in (
        select p.id from public.profiles p
        where p.user_id=(select auth.uid())
          and p.role='patient'::public.account_role
          and p.is_active=true
      )
  )
  or delivery_jobs.courier_profile_id in (
    select p.id from public.profiles p
    where p.user_id=(select auth.uid())
      and p.role='courier'::public.account_role
      and p.is_active=true
  )
);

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
      and (
        o.patient_id in (
          select p.id from public.profiles p
          where p.user_id=(select auth.uid())
            and p.role='patient'::public.account_role
            and p.is_active=true
        )
        or j.courier_profile_id in (
          select p.id from public.profiles p
          where p.user_id=(select auth.uid())
            and p.role='courier'::public.account_role
            and p.is_active=true
        )
      )
  )
);

-- Preserve access to historical financial statements for the owning courier,
-- but do not let a non-courier profile inherit access through a profile-id match.
drop policy if exists courier_ledger_read_owner on public.courier_ledger;
create policy courier_ledger_read_owner
on public.courier_ledger
for select to authenticated
using (
  courier_profile_id in (
    select p.id from public.profiles p
    where p.user_id=(select auth.uid())
      and p.role='courier'::public.account_role
  )
);

drop policy if exists courier_debt_payments_read_owner on public.courier_debt_payments;
create policy courier_debt_payments_read_owner
on public.courier_debt_payments
for select to authenticated
using (
  courier_profile_id in (
    select p.id from public.profiles p
    where p.user_id=(select auth.uid())
      and p.role='courier'::public.account_role
  )
);
