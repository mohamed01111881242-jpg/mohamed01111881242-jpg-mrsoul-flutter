-- The courier discriminator is consumed by dispatch, courier-session checks, and partner provisioning.
-- It was referenced by earlier function bodies but was missing from the base profiles schema.
alter table public.profiles
  add column if not exists courier_kind text not null default 'platform'
  check (courier_kind in ('platform','pharmacy'));

-- Serialize courier balance changes and reserve in-flight platform fees against the shared debt limit.
-- This migration changes function bodies only; it does not modify existing ledger rows.

create or replace function public.admin_record_courier_debt_payment(
  p_courier_profile_id uuid,
  p_amount_piasters integer,
  p_reference text default null
)
returns table(payment_id uuid,remaining_debt_piasters bigint)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_debt bigint;
  v_payment_id uuid;
begin
  if not private.is_active_admin() then
    raise exception 'غير مصرح بتسجيل تحصيل مديونية المندوب.';
  end if;
  if p_amount_piasters is null or p_amount_piasters<=0 then
    raise exception 'قيمة التحصيل يجب أن تكون أكبر من صفر.';
  end if;

  -- Every operation that changes or reserves courier debt locks this same profile row first.
  perform 1
  from public.profiles p
  where p.id=p_courier_profile_id
    and p.role='courier'::public.account_role
  for update;
  if not found then
    raise exception 'حساب المندوب غير موجود.';
  end if;

  select coalesce(sum(l.amount_piasters),0)::bigint into v_debt
  from public.courier_ledger l
  where l.courier_profile_id=p_courier_profile_id
    and l.entry_type in (
      'platform_fee'::public.ledger_entry_type,
      'debt_payment'::public.ledger_entry_type,
      'adjustment'::public.ledger_entry_type
    );

  if p_amount_piasters>v_debt then
    raise exception 'قيمة التحصيل أكبر من المديونية المستحقة.';
  end if;

  insert into public.courier_debt_payments(courier_profile_id,amount_piasters,received_by,reference)
  values(p_courier_profile_id,p_amount_piasters,auth.uid(),nullif(btrim(p_reference),''))
  returning id into v_payment_id;

  insert into public.courier_ledger(courier_profile_id,entry_type,amount_piasters,note,created_by)
  values(p_courier_profile_id,'debt_payment'::public.ledger_entry_type,-p_amount_piasters,'تحصيل نقدي من المندوب',auth.uid());

  return query select v_payment_id,v_debt-p_amount_piasters;
end;
$function$;

create or replace function public.courier_start_delivery_server(
  p_delivery_job_id uuid,
  p_courier_profile_id uuid,
  p_start_latitude numeric,
  p_start_longitude numeric,
  p_map_distance_km numeric
)
returns table(delivery_job_id uuid,job_status public.delivery_status,map_distance_km numeric,delivery_fee_piasters integer)
language plpgsql
security definer
set search_path = ''
as $function$
declare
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
  v_reserved bigint;
  v_gps_enabled boolean;
begin
  -- Lock the courier before the job. Completion and debt collection use the same lock order.
  perform 1
  from public.profiles p
  where p.id=p_courier_profile_id
    and p.role='courier'::public.account_role
    and p.courier_kind='platform'
    and p.is_active
  for update;
  if not found then
    raise exception 'حساب المندوب غير نشط.';
  end if;

  if p_start_latitude is null or p_start_longitude is null
     or p_start_latitude not between -90 and 90
     or p_start_longitude not between -180 and 180
     or p_map_distance_km is null
     or p_map_distance_km<=0
     or p_map_distance_km>1000 then
    raise exception 'موقع البداية أو مسافة الخريطة غير صالحين.';
  end if;

  select * into v_job
  from public.delivery_jobs j
  where j.id=p_delivery_job_id
    and j.courier_profile_id=p_courier_profile_id
    and j.status='assigned'::public.delivery_status
  for update;
  if not found then
    raise exception 'المهمة غير موجودة أو ليست مسندة إلى هذا المندوب.';
  end if;

  if exists(
    select 1 from public.delivery_stops s
    where s.delivery_job_id=v_job.id
      and (s.latitude is null or s.longitude is null)
  ) then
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
  if v_max is not null then
    v_fee:=least(v_fee,v_max);
  end if;
  v_courier_share:=round(v_fee*v_courier_pct/100.0)::integer;
  v_platform_share:=v_fee-v_courier_share;

  select coalesce(sum(l.amount_piasters),0)::bigint into v_debt
  from public.courier_ledger l
  where l.courier_profile_id=p_courier_profile_id
    and l.entry_type in (
      'platform_fee'::public.ledger_entry_type,
      'debt_payment'::public.ledger_entry_type,
      'adjustment'::public.ledger_entry_type
    );

  -- Started deliveries have a known platform share but are not posted to the ledger
  -- until successful completion. Reserve them so parallel jobs cannot overrun the limit.
  select coalesce(sum(j.platform_share_piasters),0)::bigint into v_reserved
  from public.delivery_jobs j
  where j.courier_profile_id=p_courier_profile_id
    and j.status='in_progress'::public.delivery_status;

  if coalesce(v_limit,0)>0 and v_debt+v_reserved+v_platform_share>v_limit then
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

create or replace function public.courier_complete_delivery(
  p_delivery_job_id uuid,
  p_gps_distance_km numeric,
  p_cash_collected boolean,
  p_recipient_name text,
  p_recipient_confirmation text,
  p_proof_of_delivery_path text default null
)
returns table(delivery_job_id uuid,job_status public.delivery_status,delivered_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_courier_id uuid;
  v_job public.delivery_jobs%rowtype;
  v_gps_enabled boolean;
  v_gps_distance numeric;
  v_sample_count integer;
  v_now timestamptz:=now();
begin
  -- Keep the lock order identical to start-delivery and debt collection.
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

  select * into v_job
  from public.delivery_jobs j
  where j.id=p_delivery_job_id
    and j.courier_profile_id=v_courier_id
    and j.status='in_progress'::public.delivery_status
  for update;
  if not found then
    raise exception 'مهمة التوصيل غير موجودة أو ليست قيد التنفيذ.';
  end if;

  if exists(
    select 1 from public.delivery_stops s
    where s.delivery_job_id=v_job.id and s.picked_up_at is null
  ) then
    raise exception 'لا يمكن إنهاء التوصيل قبل استلام كل الأصناف من الصيدليات.';
  end if;
  if not coalesce(p_cash_collected,false) then
    raise exception 'أكد استلام المبلغ النقدي من المريض قبل إتمام التسليم.';
  end if;
  if p_proof_of_delivery_path is null
     or char_length(p_proof_of_delivery_path)>500
     or p_proof_of_delivery_path not like (auth.uid()::text || '/delivery-proof/%')
     or not exists(
       select 1 from storage.objects so
       where so.bucket_id='mawedak-private-files'
         and so.name=p_proof_of_delivery_path
         and so.owner_id=auth.uid()::text
     ) then
    raise exception 'ارفع صورة إثبات التسليم من حسابك قبل إتمام الطلب.';
  end if;
  if p_recipient_name is null
     or char_length(btrim(p_recipient_name))<2
     or char_length(p_recipient_name)>120
     or p_recipient_confirmation is null
     or char_length(btrim(p_recipient_confirmation))<3
     or char_length(p_recipient_confirmation)>500 then
    raise exception 'أدخل اسم المستلم وتأكيد التسليم.';
  end if;

  v_gps_enabled:=coalesce((v_job.settings_snapshot->>'gps_audit_enabled')::boolean,true);
  with ordered as (
    select latitude,longitude,
      lag(latitude) over(order by created_at,id) prev_lat,
      lag(longitude) over(order by created_at,id) prev_lng
    from public.delivery_gps_samples
    where delivery_job_id=v_job.id
  )
  select count(*)::integer,
    coalesce(sum(
      case when prev_lat is null then 0 else
        2*6371*asin(sqrt(least(1.0,greatest(0.0,
          power(sin(radians(latitude-prev_lat)/2),2)
          +cos(radians(prev_lat))*cos(radians(latitude))
          *power(sin(radians(longitude-prev_lng)/2),2)
        ))))
      end
    ),0)
  into v_sample_count,v_gps_distance
  from ordered;

  if v_gps_enabled and v_sample_count<2 then
    raise exception 'بيانات GPS للمراجعة غير كافية. استمر في مشاركة الموقع ثم أعد المحاولة.';
  end if;

  update public.delivery_jobs
  set status='delivered'::public.delivery_status,
      delivered_at=v_now,
      gps_distance_km=case when v_gps_enabled then v_gps_distance else null end,
      cash_collected=true,
      recipient_name=btrim(p_recipient_name),
      recipient_confirmation=btrim(p_recipient_confirmation),
      proof_of_delivery_path=nullif(btrim(p_proof_of_delivery_path),'')
  where id=v_job.id;

  update public.pharmacy_orders
  set status='delivered'::public.pharmacy_order_status,updated_at=v_now
  where id=v_job.order_id;

  if v_job.courier_share_piasters>0 then
    insert into public.courier_ledger(
      courier_profile_id,delivery_job_id,entry_type,amount_piasters,note,created_by
    ) values(
      v_courier_id,v_job.id,'delivery_share'::public.ledger_entry_type,
      v_job.courier_share_piasters,'حصة المندوب من رسوم التوصيل',auth.uid()
    );
  end if;
  if v_job.platform_share_piasters>0 then
    insert into public.courier_ledger(
      courier_profile_id,delivery_job_id,entry_type,amount_piasters,note,created_by
    ) values(
      v_courier_id,v_job.id,'platform_fee'::public.ledger_entry_type,
      v_job.platform_share_piasters,'مستحق المنصة من التحصيل النقدي',auth.uid()
    );
  end if;

  insert into public.notifications(
    recipient_profile_id,event_type,title,message,related_type,related_id
  )
  select o.patient_id,'delivery_completed','تم تسليم طلب الدواء',
    'تم تسليم طلبك بنجاح. شكرًا لاستخدام موعدك فارما.','delivery_job',v_job.id
  from public.pharmacy_orders o
  where o.id=v_job.order_id;

  return query select v_job.id,'delivered'::public.delivery_status,v_now;
end;
$function$;

-- Preserve the existing least-privilege grants on the replaced RPCs.
