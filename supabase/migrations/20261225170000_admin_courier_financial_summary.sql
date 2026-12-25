-- Admin-only courier debt and payable summary.
create or replace function public.admin_get_courier_financials()
returns table(
  courier_profile_id uuid,
  full_name text,
  area text,
  current_platform_debt_piasters bigint,
  courier_share_due_piasters bigint,
  delivered_jobs bigint,
  last_debt_payment_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $function$
begin
  if not private.is_active_admin() then raise exception 'غير مصرح بعرض حسابات المندوبين.'; end if;
  return query
  select p.id,p.full_name,p.area,
    coalesce(sum(l.amount_piasters) filter(where l.entry_type in (
      'platform_fee'::public.ledger_entry_type,'debt_payment'::public.ledger_entry_type,'adjustment'::public.ledger_entry_type
    )),0)::bigint,
    coalesce(sum(l.amount_piasters) filter(where l.entry_type='delivery_share'::public.ledger_entry_type),0)::bigint,
    count(distinct j.id) filter(where j.status='delivered'::public.delivery_status)::bigint,
    max(dp.created_at)
  from public.profiles p
  left join public.courier_ledger l on l.courier_profile_id=p.id
  left join public.delivery_jobs j on j.courier_profile_id=p.id
  left join public.courier_debt_payments dp on dp.courier_profile_id=p.id
  where p.role='courier'::public.account_role and p.courier_kind='platform'
  group by p.id,p.full_name,p.area
  order by coalesce(sum(l.amount_piasters) filter(where l.entry_type in (
    'platform_fee'::public.ledger_entry_type,'debt_payment'::public.ledger_entry_type,'adjustment'::public.ledger_entry_type
  )),0) desc,p.full_name;
end;
$function$;
revoke all on function public.admin_get_courier_financials() from public,anon;
grant execute on function public.admin_get_courier_financials() to authenticated;
