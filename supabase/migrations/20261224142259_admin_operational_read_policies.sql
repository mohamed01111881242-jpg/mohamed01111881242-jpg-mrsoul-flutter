
do $$
begin
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='profiles' and policyname='profiles_admin_read_all') then
    create policy profiles_admin_read_all on public.profiles for select to authenticated
    using (exists (select 1 from public.profiles me where me.user_id=(select auth.uid()) and me.role='admin'::account_role and me.is_active=true));
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='clinics' and policyname='clinics_admin_read_all') then
    create policy clinics_admin_read_all on public.clinics for select to authenticated
    using (exists (select 1 from public.profiles me where me.user_id=(select auth.uid()) and me.role='admin'::account_role and me.is_active=true));
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='appointments' and policyname='appointments_admin_read_all') then
    create policy appointments_admin_read_all on public.appointments for select to authenticated
    using (exists (select 1 from public.profiles me where me.user_id=(select auth.uid()) and me.role='admin'::account_role and me.is_active=true));
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='pharmacies' and policyname='pharmacies_admin_read_all') then
    create policy pharmacies_admin_read_all on public.pharmacies for select to authenticated
    using (exists (select 1 from public.profiles me where me.user_id=(select auth.uid()) and me.role='admin'::account_role and me.is_active=true));
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='delivery_jobs' and policyname='delivery_jobs_admin_read_all') then
    create policy delivery_jobs_admin_read_all on public.delivery_jobs for select to authenticated
    using (exists (select 1 from public.profiles me where me.user_id=(select auth.uid()) and me.role='admin'::account_role and me.is_active=true));
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='pharmacy_orders' and policyname='pharmacy_orders_admin_read_all') then
    create policy pharmacy_orders_admin_read_all on public.pharmacy_orders for select to authenticated
    using (exists (select 1 from public.profiles me where me.user_id=(select auth.uid()) and me.role='admin'::account_role and me.is_active=true));
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='pharmacy_quotes' and policyname='pharmacy_quotes_admin_read_all') then
    create policy pharmacy_quotes_admin_read_all on public.pharmacy_quotes for select to authenticated
    using (exists (select 1 from public.profiles me where me.user_id=(select auth.uid()) and me.role='admin'::account_role and me.is_active=true));
  end if;
end $$;