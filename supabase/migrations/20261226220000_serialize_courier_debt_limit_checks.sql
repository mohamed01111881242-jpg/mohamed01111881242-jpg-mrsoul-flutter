-- Serialize each courier's concurrent delivery starts against the shared debt cap.
create or replace function public.courier_start_delivery(
  p_delivery_job_id uuid,
  p_start_latitude numeric,
  p_start_longitude numeric,
  p_map_distance_km numeric
)
returns table(
  delivery_job_id uuid,
  job_status public.delivery_status,
  map_distance_km numeric,
  delivery_fee_piasters integer
)
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_courier_id uuid;
  v_job public.delivery_jobs%rowtype;
  v_rate integer;
  v_courier_pct integer;
  v_platform_pct integer;
  v_min integer;
  v_max integer;
  v_limit integer;
  v_fee integer;
  v_courier_share integer;
  v_platform_share integer;
  v_debt bigint;
  v_gps_enabled boolean;
begin
  -- This row lock is shared with admin debt collection and serializes
  -- all concurrent starts by this courier before the debt cap is checked.
  select p.id into v_courier_id
  from public.profiles p
  where p.user_id=(select auth.uid())
    and p.role='courier'::public.account_role
    and p.courier_kind='platform'
    and p.is_active
  for update;

  if v_courier_id is null then
    raise exception 'يجب تسجيل الدخول بحساب مندوب منصة نشط.';
  end if;

  if p_start_latitude is null or p_start_longitude is null
     or p_start_latitude not between -90 and 90
     or p_start_longitude not between -180 and 180
     or p_map_distance_km is null or p_map_distance_km<=0 or p_map_distance_km>1000 then
    raise exception 'موقع البداية أو مسافة الخريطة غير صالحين.';
  end if;

  select * into v_job
  from public.delivery_jobs j
  where j.id=p_delivery_job_id
    and j.courier_profile_id=v_courier_id
    and j.status='assigned'::public.delivery_status
  for update;

  if not found then
    raise exception 'مهمة التوصيل غير موجودة أو ليست مسندة إليك.';
  end if;

  if exists(select 1 from public.delivery_stops s
    where s.delivery_job_id=v_job.id and (s.latitude is null or s.longitude is null)) then
    raise exception 'إحدى محطات الصيدليات لا تحتوي على موقع صالح.';
  end if;

  select
    (v_job.settings_snapshot->>'price_per_km_piasters')::integer,
    (v_job.settings_snapshot->>'courier_share_percent')::integer,
    (v_job.settings_snapshot->>'platform_share_percent')::integer,
    (v_job.settings_snapshot->>'minimum_delivery_fee_piasters')::integer,
    nullif(v_job.settings_snapshot->>'maximum_delivery_fee_piasters','')::integer,
    (v_job.settings_snapshot->>'courier_debt_limit_piasters')::integer,
    coalesce((v_job.settings_snapshot->>'gps_audit_enabled')::boolean,true)
  into v_rate,v_courier_pct,v_platform_pct,v_min,v_max,v_limit,v_gps_enabled;

  if v_rate is null or v_courier_pct is null or v_platform_pct is null
     or v_courier_pct+v_platform_pct<>100 then
    raise exception 'لقطة إعدادات التوصيل غير مكتملة.';
  end if;

  v_fee:=ceil(p_map_distance_km*v_rate)::integer;
  v_fee:=greatest(v_fee,coalesce(v_min,0));
  if v_max is not null then v_fee:=least(v_fee,v_max); end if;

  v_courier_share:=round(v_fee*v_courier_pct/100.0)::integer;
  v_platform_share:=v_fee-v_courier_share;

  select coalesce(sum(l.amount_piasters),0)::bigint into v_debt
  from public.courier_ledger l
  where l.courier_profile_id=v_courier_id
    and l.entry_type in (
      'platform_fee'::public.ledger_entry_type,
      'debt_payment'::public.ledger_entry_type,
      'adjustment'::public.ledger_entry_type
    );

  if coalesce(v_limit,0)>0 and v_debt+v_platform_share>v_limit then
    raise exception 'تجاوزت المديونية الحد الموحد للمندوبين. راجع الإدارة قبل بدء المهمة.';
  end if;

  update public.delivery_jobs
  set status='in_progress'::public.delivery_status,
      billing_distance_km=p_map_distance_km,
      delivery_fee_piasters=v_fee,
      courier_share_piasters=v_courier_share,
      platform_share_piasters=v_platform_share,
      courier_start_latitude=p_start_latitude,
      courier_start_longitude=p_start_longitude,
      gps_distance_km=case when v_gps_enabled then 0 else null end,
      last_gps_latitude=case when v_gps_enabled then p_start_latitude else null end,
      last_gps_longitude=case when v_gps_enabled then p_start_longitude else null end,
      pickup_started_at=now(),
      gps_started_at=case when v_gps_enabled then now() else null end
  where id=v_job.id;

  update public.pharmacy_orders
  set delivery_fee_piasters=v_fee,
      total_piasters=items_subtotal_piasters+v_fee,
      updated_at=now()
  where id=v_job.order_id;

  return query select v_job.id,'in_progress'::public.delivery_status,p_map_distance_km,v_fee;
end;
$function$;

comment on function public.courier_start_delivery(uuid,numeric,numeric,numeric)
is 'Starts a courier delivery while locking the courier profile before checking the shared debt limit, serializing concurrent starts and admin debt collections.';
