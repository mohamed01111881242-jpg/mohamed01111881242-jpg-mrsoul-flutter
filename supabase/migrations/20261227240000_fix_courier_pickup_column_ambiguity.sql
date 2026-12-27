-- Qualify picked_up_at because it is both a delivery_stops column and a RETURNS TABLE output.
create or replace function public.courier_pickup_delivery_stop(
  p_delivery_job_id uuid,
  p_stop_id uuid
)
returns table(stop_id uuid,picked_up_at timestamptz,all_stops_picked boolean)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_courier_id uuid;
  v_stop public.delivery_stops%rowtype;
  v_picked timestamptz;
  v_all boolean;
begin
  select p.id into v_courier_id
  from public.profiles p
  where p.user_id=(select auth.uid())
    and p.role='courier'::public.account_role
    and p.courier_kind='platform'
    and p.is_active;
  if v_courier_id is null then
    raise exception 'يجب تسجيل الدخول بحساب مندوب منصة نشط.';
  end if;

  if not exists(
    select 1 from public.delivery_jobs j
    where j.id=p_delivery_job_id
      and j.courier_profile_id=v_courier_id
      and j.status='in_progress'::public.delivery_status
  ) then
    raise exception 'المهمة ليست قيد التنفيذ أو لا تتبع حسابك.';
  end if;

  select * into v_stop
  from public.delivery_stops s
  where s.id=p_stop_id and s.delivery_job_id=p_delivery_job_id
  for update;
  if not found then
    raise exception 'محطة الاستلام غير موجودة.';
  end if;

  if exists(
    select 1 from public.delivery_stops prev
    where prev.delivery_job_id=p_delivery_job_id
      and prev.stop_order<v_stop.stop_order
      and prev.picked_up_at is null
  ) then
    raise exception 'يجب استلام المحطة السابقة أولًا حسب ترتيب المسار.';
  end if;

  update public.delivery_stops s
  set picked_up_at=coalesce(s.picked_up_at,now())
  where s.id=p_stop_id
  returning s.picked_up_at into v_picked;

  select not exists(
    select 1 from public.delivery_stops s
    where s.delivery_job_id=p_delivery_job_id and s.picked_up_at is null
  ) into v_all;

  if v_all then
    update public.pharmacy_orders o
    set status='picked_up'::public.pharmacy_order_status,updated_at=now()
    from public.delivery_jobs j
    where j.id=p_delivery_job_id and o.id=j.order_id;
  end if;

  return query select p_stop_id,v_picked,v_all;
end;
$function$;
