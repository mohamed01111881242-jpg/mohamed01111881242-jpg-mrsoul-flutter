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
    coalesce((select sum(l.amount_piasters)::bigint from public.courier_ledger l
      where l.courier_profile_id=p.id and l.entry_type in (
        'platform_fee'::public.ledger_entry_type,'debt_payment'::public.ledger_entry_type,'adjustment'::public.ledger_entry_type
      )),0),
    coalesce((select sum(l.amount_piasters)::bigint from public.courier_ledger l
      where l.courier_profile_id=p.id and l.entry_type='delivery_share'::public.ledger_entry_type),0),
    (select count(*)::bigint from public.delivery_jobs j where j.courier_profile_id=p.id and j.status='delivered'::public.delivery_status),
    (select max(dp.created_at) from public.courier_debt_payments dp where dp.courier_profile_id=p.id)
  from public.profiles p
  where p.role='courier'::public.account_role and p.courier_kind='platform'
  order by 4 desc,p.full_name;
end;
$function$;
revoke all on function public.admin_get_courier_financials() from public,anon;
grant execute on function public.admin_get_courier_financials() to authenticated;
