
alter table public.clinics
  add column if not exists owner_profile_id uuid references public.profiles(id);

create or replace function public.audit_commission_settings()
returns trigger language plpgsql security definer set search_path = public
as $$
begin
  insert into public.commission_settings_audit(old_values,new_values,changed_by)
  values (to_jsonb(old),to_jsonb(new),auth.uid());
  new.updated_at := now();
  new.updated_by := auth.uid();
  return new;
end;
$$;

drop trigger if exists trg_commission_settings_audit on public.commission_settings;
create trigger trg_commission_settings_audit
before update on public.commission_settings
for each row execute function public.audit_commission_settings();

create or replace function public.record_clinic_commission()
returns trigger language plpgsql security definer set search_path = public
as $$
declare fee integer; partner uuid;
begin
  if new.status = 'completed' and old.status is distinct from new.status then
    select clinic_fixed_fee_piasters into fee from public.commission_settings where id=1;
    select owner_profile_id into partner from public.clinics where id=new.clinic_id;
    insert into public.commission_ledger(source_type,source_id,partner_profile_id,fixed_fee_piasters,status,notes)
    values ('clinic_booking',new.id,partner,coalesce(fee,1000),'pending_review','Auto-created on completed appointment; review only')
    on conflict (source_type,source_id) do nothing;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_record_clinic_commission on public.appointments;
create trigger trg_record_clinic_commission
after update of status on public.appointments
for each row execute function public.record_clinic_commission();

create or replace function public.record_pharmacy_commissions()
returns trigger language plpgsql security definer set search_path = public
as $$
declare fee integer;
begin
  if new.status = 'delivered' and old.status is distinct from new.status then
    select pharmacy_fixed_fee_piasters into fee from public.commission_settings where id=1;
    insert into public.commission_ledger(source_type,source_id,partner_profile_id,fixed_fee_piasters,status,notes)
    select 'pharmacy_order', q.id, ph.profile_id, coalesce(fee,1000), 'pending_review',
           'Per accepted pharmacy quote on delivered order; review only'
    from public.pharmacy_quotes q
    join public.pharmacies ph on ph.id=q.pharmacy_id
    where q.order_id=new.id and q.status='accepted'
    on conflict (source_type,source_id) do nothing;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_record_pharmacy_commissions on public.pharmacy_orders;
create trigger trg_record_pharmacy_commissions
after update of status on public.pharmacy_orders
for each row execute function public.record_pharmacy_commissions();

create or replace view public.admin_commission_report
with (security_invoker = true) as
select source_type,
       count(*) as operation_count,
       sum(fixed_fee_piasters)::bigint as total_fee_piasters,
       count(*) filter (where status='pending_review') as pending_review_count,
       sum(fixed_fee_piasters) filter (where status='pending_review')::bigint as pending_review_piasters,
       count(*) filter (where status='approved') as approved_count,
       count(*) filter (where status='settled') as settled_count,
       sum(fixed_fee_piasters) filter (where status='settled')::bigint as settled_piasters
from public.commission_ledger
group by source_type;

alter table public.commission_settings_audit enable row level security;
drop policy if exists commission_settings_audit_admin_read on public.commission_settings_audit;
create policy commission_settings_audit_admin_read on public.commission_settings_audit
for select to authenticated
using (exists (select 1 from public.profiles p where p.user_id=(select auth.uid()) and p.role='admin'::account_role and p.is_active=true));

revoke all on public.admin_commission_report from anon, authenticated;
grant select on public.admin_commission_report to authenticated;
