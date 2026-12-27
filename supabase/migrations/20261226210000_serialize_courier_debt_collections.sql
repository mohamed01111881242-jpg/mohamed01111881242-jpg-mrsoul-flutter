-- Serialize admin debt collections per courier so concurrent sessions cannot
-- both validate against the same pre-payment balance.
create or replace function public.admin_record_courier_debt_payment(
  p_courier_profile_id uuid,
  p_amount_piasters integer,
  p_reference text default null
)
returns table(payment_id uuid, remaining_debt_piasters bigint)
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_debt bigint;
  v_payment_id uuid;
  v_locked_courier_id uuid;
begin
  if not private.is_active_admin() then
    raise exception 'غير مصرح بتسجيل تحصيل مديونية المندوب.';
  end if;

  if p_amount_piasters is null or p_amount_piasters <= 0 then
    raise exception 'قيمة التحصيل يجب أن تكون أكبر من صفر.';
  end if;

  -- Lock the courier profile before reading the ledger. Every collection
  -- through this RPC for the same courier now validates in sequence.
  select p.id
    into v_locked_courier_id
  from public.profiles p
  where p.id = p_courier_profile_id
    and p.role = 'courier'::public.account_role
  for update;

  if not found then
    raise exception 'حساب المندوب غير موجود.';
  end if;

  select coalesce(sum(l.amount_piasters), 0)::bigint
    into v_debt
  from public.courier_ledger l
  where l.courier_profile_id = p_courier_profile_id
    and l.entry_type in (
      'platform_fee'::public.ledger_entry_type,
      'debt_payment'::public.ledger_entry_type,
      'adjustment'::public.ledger_entry_type
    );

  if p_amount_piasters > v_debt then
    raise exception 'قيمة التحصيل أكبر من المديونية المستحقة.';
  end if;

  insert into public.courier_debt_payments(
    courier_profile_id, amount_piasters, received_by, reference
  )
  values (
    p_courier_profile_id, p_amount_piasters, auth.uid(),
    nullif(btrim(p_reference), '')
  )
  returning id into v_payment_id;

  insert into public.courier_ledger(
    courier_profile_id, entry_type, amount_piasters, note, created_by
  )
  values (
    p_courier_profile_id,
    'debt_payment'::public.ledger_entry_type,
    -p_amount_piasters,
    'تحصيل نقدي من المندوب',
    auth.uid()
  );

  return query select v_payment_id, v_debt - p_amount_piasters;
end;
$function$;

comment on function public.admin_record_courier_debt_payment(uuid, integer, text)
is 'Admin-only debt collection; serializes concurrent collections by locking the courier profile row before reading the ledger.';
