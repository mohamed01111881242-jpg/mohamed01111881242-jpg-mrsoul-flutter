-- Qualify the target table columns because prepared_at is also a RETURNS TABLE output variable.
create or replace function public.pharmacy_mark_quote_ready(p_quote_id uuid)
returns table(quote_id uuid,prepared_at timestamptz,all_pharmacies_ready boolean)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_profile_id uuid;
  v_pharmacy_id uuid;
  v_order_id uuid;
  v_prepared timestamptz;
  v_all boolean;
begin
  select p.id into v_profile_id
  from public.profiles p
  where p.user_id=(select auth.uid())
    and p.role='pharmacy'::public.account_role
    and p.is_active;
  if v_profile_id is null then
    raise exception 'يجب تسجيل الدخول بحساب صيدلية نشط.';
  end if;

  select ph.id into v_pharmacy_id
  from public.pharmacies ph
  where ph.profile_id=v_profile_id and ph.is_active and ph.is_verified;
  if v_pharmacy_id is null then
    raise exception 'الصيدلية غير مفعلة أو لم يتم توثيقها.';
  end if;

  select q.order_id into v_order_id
  from public.pharmacy_quotes q
  join public.pharmacy_orders o on o.id=q.order_id
  where q.id=p_quote_id
    and q.pharmacy_id=v_pharmacy_id
    and q.status='accepted'
    and o.status in ('approved'::public.pharmacy_order_status,'preparing'::public.pharmacy_order_status)
  for update of q,o;
  if v_order_id is null then
    raise exception 'العرض غير معتمد أو لم يعد قابلًا للتجهيز.';
  end if;

  update public.pharmacy_quotes q
  set prepared_at=coalesce(q.prepared_at,now()),
      prepared_by=v_profile_id
  where q.id=p_quote_id
  returning q.prepared_at into v_prepared;

  select not exists(
    select 1 from public.pharmacy_quotes q
    where q.order_id=v_order_id
      and q.status='accepted'
      and q.prepared_at is null
  ) into v_all;

  return query select p_quote_id,v_prepared,v_all;
end;
$function$;
