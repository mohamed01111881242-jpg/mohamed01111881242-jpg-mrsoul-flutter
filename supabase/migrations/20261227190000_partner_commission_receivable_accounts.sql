-- Provider commission receivables: customers pay providers directly; the platform records only its
-- commission receivable from clinics/pharmacies and records provider-to-platform settlements.
alter table public.commission_ledger
  add column if not exists settlement_reference text;

-- Pharmacy commission rows must be attributed to the pharmacy's own profile.
update public.commission_ledger cl
set partner_profile_id = ph.profile_id
from public.pharmacy_quotes q
join public.pharmacies ph on ph.id=q.pharmacy_id
where cl.source_type='pharmacy_order'
  and cl.source_id=q.id
  and cl.partner_profile_id is null;

-- Keep the clinic owner attribution explicit for historical rows where ownership is available.
update public.commission_ledger cl
set partner_profile_id = c.owner_profile_id
from public.appointments a
join public.clinics c on c.id=a.clinic_id
where cl.source_type='clinic_booking'
  and cl.source_id=a.id
  and cl.partner_profile_id is null;

drop policy if exists commission_ledger_partner_read_own on public.commission_ledger;
create policy commission_ledger_partner_read_own on public.commission_ledger
for select to authenticated
using (
  partner_profile_id in (
    select p.id from public.profiles p
    where p.user_id=(select auth.uid())
      and p.role in ('doctor'::public.account_role,'pharmacy'::public.account_role)
      and p.is_active
  )
);

create table if not exists public.partner_commission_receipts (
  id uuid primary key default gen_random_uuid(),
  commission_ledger_id uuid not null unique references public.commission_ledger(id),
  partner_profile_id uuid not null references public.profiles(id),
  amount_piasters integer not null check (amount_piasters > 0),
  received_by uuid not null references auth.users(id),
  reference text,
  received_at timestamptz not null default now()
);
alter table public.partner_commission_receipts enable row level security;
drop policy if exists partner_commission_receipts_admin_read on public.partner_commission_receipts;
create policy partner_commission_receipts_admin_read on public.partner_commission_receipts
for select to authenticated using (private.is_active_admin());
revoke all on public.partner_commission_receipts from public,anon,authenticated;

create or replace function public.partner_get_my_commission_account()
returns table(
  ledger_id uuid,
  source_type text,
  source_id uuid,
  commission_piasters integer,
  commission_status text,
  calculated_at timestamptz,
  total_pending_review_piasters bigint,
  total_approved_due_piasters bigint,
  total_settled_piasters bigint
)
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare v_profile_id uuid;
begin
  select p.id into v_profile_id
  from public.profiles p
  where p.user_id=(select auth.uid())
    and p.role in ('doctor'::public.account_role,'pharmacy'::public.account_role)
    and p.is_active;
  if v_profile_id is null then raise exception 'يجب تسجيل الدخول بحساب مقدم خدمة نشط.'; end if;

  return query
  with mine as (
    select cl.* from public.commission_ledger cl
    where cl.partner_profile_id=v_profile_id
  ), totals as (
    select
      coalesce(sum(fixed_fee_piasters) filter(where status in ('pending_review','reviewed')),0)::bigint pending_amount,
      coalesce(sum(fixed_fee_piasters) filter(where status='approved'),0)::bigint approved_amount,
      coalesce(sum(fixed_fee_piasters) filter(where status='settled'),0)::bigint settled_amount
    from mine
  )
  select m.id,m.source_type,m.source_id,m.fixed_fee_piasters,m.status,m.calculated_at,
    t.pending_amount,t.approved_amount,t.settled_amount
  from mine m cross join totals t
  order by m.calculated_at desc,m.id;
end;
$function$;

create or replace function public.admin_approve_partner_commission(p_commission_ledger_id uuid,p_note text default null)
returns table(ledger_id uuid,partner_profile_id uuid,commission_piasters integer,commission_status text)
language plpgsql
security definer
set search_path = ''
as $function$
declare v_row public.commission_ledger%rowtype;
begin
  if not private.is_active_admin() then raise exception 'غير مصرح بمراجعة عمولات مقدمي الخدمة.'; end if;
  select * into v_row from public.commission_ledger
  where id=p_commission_ledger_id for update;
  if not found then raise exception 'سجل العمولة غير موجود.'; end if;
  if v_row.status not in ('pending_review','reviewed') then
    raise exception 'لا يمكن اعتماد هذا السجل في حالته الحالية.';
  end if;
  if v_row.partner_profile_id is null then
    raise exception 'لا يوجد مقدم خدمة مرتبط بسجل العمولة؛ راجع ربط الحساب أولًا.';
  end if;
  update public.commission_ledger
  set status='approved',reviewed_at=now(),notes=concat_ws(E'\n',nullif(notes,''),nullif(btrim(p_note),''))
  where id=v_row.id;
  return query select v_row.id,v_row.partner_profile_id,v_row.fixed_fee_piasters,'approved'::text;
end;
$function$;

create or replace function public.admin_record_partner_commission_receipt(
  p_commission_ledger_id uuid,
  p_reference text default null
)
returns table(receipt_id uuid,partner_profile_id uuid,amount_piasters integer,remaining_approved_due_piasters bigint)
language plpgsql
security definer
set search_path = ''
as $function$
declare v_row public.commission_ledger%rowtype; v_receipt_id uuid; v_remaining bigint;
begin
  if not private.is_active_admin() then raise exception 'غير مصرح بتسجيل تسوية عمولة مقدم الخدمة.'; end if;
  select * into v_row from public.commission_ledger
  where id=p_commission_ledger_id for update;
  if not found then raise exception 'سجل العمولة غير موجود.'; end if;
  if v_row.status<>'approved' then raise exception 'يجب اعتماد العمولة قبل تسجيل تسويتها.'; end if;
  if v_row.partner_profile_id is null then raise exception 'سجل العمولة غير مرتبط بمقدم خدمة.'; end if;

  insert into public.partner_commission_receipts(
    commission_ledger_id,partner_profile_id,amount_piasters,received_by,reference
  ) values(v_row.id,v_row.partner_profile_id,v_row.fixed_fee_piasters,auth.uid(),nullif(btrim(p_reference),''))
  returning id into v_receipt_id;

  update public.commission_ledger
  set status='settled',settled_at=now(),settlement_reference=nullif(btrim(p_reference),'')
  where id=v_row.id;

  select coalesce(sum(fixed_fee_piasters),0)::bigint into v_remaining
  from public.commission_ledger
  where partner_profile_id=v_row.partner_profile_id and status='approved';
  return query select v_receipt_id,v_row.partner_profile_id,v_row.fixed_fee_piasters,v_remaining;
end;
$function$;

revoke all on function public.partner_get_my_commission_account() from public,anon;
revoke all on function public.admin_approve_partner_commission(uuid,text) from public,anon;
revoke all on function public.admin_record_partner_commission_receipt(uuid,text) from public,anon;
grant execute on function public.partner_get_my_commission_account() to authenticated;
grant execute on function public.admin_approve_partner_commission(uuid,text) to authenticated;
grant execute on function public.admin_record_partner_commission_receipt(uuid,text) to authenticated;


create or replace function public.admin_get_partner_commissions()
returns table(
  ledger_id uuid,
  source_type text,
  source_id uuid,
  partner_profile_id uuid,
  partner_name text,
  partner_role public.account_role,
  commission_piasters integer,
  commission_status text,
  calculated_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $function$
begin
  if not private.is_active_admin() then raise exception 'غير مصرح بعرض حسابات مقدمي الخدمة.'; end if;
  return query
  select cl.id,cl.source_type,cl.source_id,cl.partner_profile_id,p.full_name,p.role,
    cl.fixed_fee_piasters,cl.status,cl.calculated_at
  from public.commission_ledger cl
  left join public.profiles p on p.id=cl.partner_profile_id
  order by case cl.status when 'pending_review' then 1 when 'reviewed' then 2 when 'approved' then 3 else 4 end,
    cl.calculated_at desc;
end;
$function$;
revoke all on function public.admin_get_partner_commissions() from public,anon;
grant execute on function public.admin_get_partner_commissions() to authenticated;

-- Replace the pharmacy trigger so each accepted quote is charged to the correct pharmacy profile.
create or replace function public.record_pharmacy_commissions()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare fee integer;
begin
  if new.status = 'delivered' and old.status is distinct from new.status then
    select pharmacy_fixed_fee_piasters into fee from public.commission_settings where id=1;
    insert into public.commission_ledger(source_type,source_id,partner_profile_id,fixed_fee_piasters,status,notes)
    select 'pharmacy_order',q.id,ph.profile_id,coalesce(fee,1000),'pending_review',
      'Per accepted pharmacy quote; platform receivable from pharmacy; customer pays pharmacy directly'
    from public.pharmacy_quotes q
    join public.pharmacies ph on ph.id=q.pharmacy_id
    where q.order_id=new.id and q.status='accepted'
    on conflict (source_type,source_id) do nothing;
  end if;
  return new;
end;
$$;
