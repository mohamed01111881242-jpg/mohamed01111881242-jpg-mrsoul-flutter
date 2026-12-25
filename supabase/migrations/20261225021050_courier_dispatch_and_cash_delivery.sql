-- Courier dispatch, map-distance billing, ordered pharmacy pickup, and cash settlement.
alter table public.pharmacy_orders
  add column if not exists delivery_latitude numeric,
  add column if not exists delivery_longitude numeric;
alter table public.pharmacy_orders
  drop constraint if exists pharmacy_orders_delivery_coordinates_pair_check,
  add constraint pharmacy_orders_delivery_coordinates_pair_check
    check ((delivery_latitude is null) = (delivery_longitude is null)),
  add constraint pharmacy_orders_delivery_latitude_range
    check (delivery_latitude is null or delivery_latitude between -90 and 90),
  add constraint pharmacy_orders_delivery_longitude_range
    check (delivery_longitude is null or delivery_longitude between -180 and 180);

alter table public.delivery_jobs
  add column if not exists courier_start_latitude numeric,
  add column if not exists courier_start_longitude numeric;
alter table public.delivery_jobs
  add constraint delivery_jobs_courier_start_coordinates_pair_check
    check ((courier_start_latitude is null) = (courier_start_longitude is null)),
  add constraint delivery_jobs_courier_start_latitude_range
    check (courier_start_latitude is null or courier_start_latitude between -90 and 90),
  add constraint delivery_jobs_courier_start_longitude_range
    check (courier_start_longitude is null or courier_start_longitude between -180 and 180);

alter table public.delivery_jobs
  add column if not exists last_gps_latitude numeric,
  add column if not exists last_gps_longitude numeric;
alter table public.delivery_jobs
  add constraint delivery_jobs_last_gps_coordinates_pair_check
    check ((last_gps_latitude is null) = (last_gps_longitude is null)),
  add constraint delivery_jobs_last_gps_latitude_range
    check (last_gps_latitude is null or last_gps_latitude between -90 and 90),
  add constraint delivery_jobs_last_gps_longitude_range
    check (last_gps_longitude is null or last_gps_longitude between -180 and 180);

create or replace function public.patient_request_pharmacy_delivery(
  p_prescription_id uuid,
  p_delivery_address text,
  p_delivery_area text,
  p_delivery_latitude numeric,
  p_delivery_longitude numeric
)
returns table(order_id uuid, order_status public.pharmacy_order_status, first_pharmacy_name text)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_patient_id uuid;
  v_area text;
  v_pharmacy_id uuid;
  v_pharmacy_name text;
  v_order_id uuid;
  v_quote_id uuid;
begin
  select p.id into v_patient_id from public.profiles p
  where p.user_id=(select auth.uid()) and p.role='patient'::public.account_role and p.is_active=true;
  if v_patient_id is null then raise exception 'يجب تسجيل الدخول بحساب مريض نشط.'; end if;
  if p_delivery_address is null or char_length(btrim(p_delivery_address))<8 or char_length(p_delivery_address)>500 then
    raise exception 'اكتب عنوان التوصيل بالتفصيل.';
  end if;
  if p_delivery_latitude is null or p_delivery_longitude is null
     or p_delivery_latitude not between -90 and 90 or p_delivery_longitude not between -180 and 180 then
    raise exception 'حدد موقع التسليم على الخريطة أو اسمح بتحديد موقعك الحالي.';
  end if;
  if p_delivery_area is null or char_length(btrim(p_delivery_area))<2 or char_length(p_delivery_area)>100 then
    raise exception 'حدد منطقة التوصيل.';
  end if;
  if not exists(select 1 from public.prescriptions pr where pr.id=p_prescription_id and pr.patient_id=v_patient_id and pr.status='issued'::public.prescription_status) then
    raise exception 'الروشتة غير موجودة أو غير صادرة لحسابك.';
  end if;
  if not exists(select 1 from public.delivery_settings ds where ds.id=1 and ds.pharmacy_orders_enabled) then
    raise exception 'طلب توصيل الدواء متوقف مؤقتًا.';
  end if;
  select sa.name into v_area from public.service_areas sa
  where sa.name=btrim(p_delivery_area) and sa.is_active and sa.pharmacy_orders_enabled and sa.delivery_enabled;
  if v_area is null then raise exception 'منطقة التوصيل غير مفعلة حاليًا.'; end if;
  select ph.id,ph.name into v_pharmacy_id,v_pharmacy_name
  from public.pharmacies ph join public.profiles pp on pp.id=ph.profile_id
  where ph.area=v_area and ph.is_active and ph.is_verified and ph.delivery_available
    and pp.role='pharmacy'::public.account_role and pp.is_active
  order by ph.created_at,ph.id limit 1;
  if v_pharmacy_id is null then raise exception 'لا توجد صيدلية مفعلة تستقبل الطلبات في هذه المنطقة حاليًا.'; end if;
  insert into public.pharmacy_orders(prescription_id,patient_id,status,delivery_address,delivery_area,delivery_latitude,delivery_longitude)
  values(p_prescription_id,v_patient_id,'awaiting_quotes'::public.pharmacy_order_status,btrim(p_delivery_address),v_area,p_delivery_latitude,p_delivery_longitude)
  returning id into v_order_id;
  insert into public.pharmacy_quotes(order_id,pharmacy_id,status)
  values(v_order_id,v_pharmacy_id,'pending') returning id into v_quote_id;
  insert into public.pharmacy_quote_items(quote_id,prescription_item_id,available,quantity)
  select v_quote_id,pi.id,false,pi.quantity from public.prescription_items pi
  where pi.prescription_id=p_prescription_id order by pi.sort_order,pi.id;
  if not exists(select 1 from public.pharmacy_quote_items qi where qi.quote_id=v_quote_id) then
    raise exception 'الروشتة لا تحتوي على أصناف قابلة للطلب.';
  end if;
  insert into public.notifications(recipient_profile_id,event_type,title,message,related_type,related_id)
  values(v_pharmacy_id,'pharmacy_quote_requested','طلب تسعير روشتة جديد',
    'لديك طلب جديد لتحديد توافر وأسعار أصناف روشتة. راجع الأصناف من حساب الصيدلية.','pharmacy_order',v_order_id);
  return query select v_order_id,'awaiting_quotes'::public.pharmacy_order_status,v_pharmacy_name;
exception when unique_violation then raise exception 'يوجد طلب توصيل قائم لهذه الروشتة بالفعل.';
end;
$function$;
revoke all on function public.patient_request_pharmacy_delivery(uuid,text,text) from public,anon,authenticated;
revoke all on function public.patient_request_pharmacy_delivery(uuid,text,text,numeric,numeric) from public,anon;
grant execute on function public.patient_request_pharmacy_delivery(uuid,text,text,numeric,numeric) to authenticated;
-- Disable the older overload that did not require delivery coordinates.
revoke all on function public.patient_request_pharmacy_delivery(uuid,text,text) from public,anon,authenticated;

create or replace function public.admin_get_dispatchable_orders()
returns table(
  order_id uuid,
  requested_at timestamptz,
  delivery_area text,
  delivery_address text,
  delivery_latitude numeric,
  delivery_longitude numeric,
  patient_name text,
  items_subtotal_piasters integer,
  pharmacies jsonb
)
language plpgsql
stable
security definer
set search_path = ''
as $function$
begin
  if not private.is_active_admin() then raise exception 'غير مصرح بعرض طلبات التوصيل.'; end if;
  return query
  select o.id,o.created_at,o.delivery_area,o.delivery_address,o.delivery_latitude,o.delivery_longitude,
    p.full_name,o.items_subtotal_piasters,
    coalesce((
      select jsonb_agg(jsonb_build_object(
        'pharmacy_id',ph.id,'name',ph.name,'address',ph.address,'latitude',ph.latitude,'longitude',ph.longitude
      ) order by q.created_at,ph.name)
      from public.pharmacy_quotes q join public.pharmacies ph on ph.id=q.pharmacy_id
      where q.order_id=o.id and q.status='accepted'
    ),'[]'::jsonb)
  from public.pharmacy_orders o
  join public.profiles p on p.id=o.patient_id
  where o.status='approved'::public.pharmacy_order_status
    and o.patient_approved_at is not null
    and not exists(select 1 from public.delivery_jobs j where j.order_id=o.id)
  order by o.created_at;
end;
$function$;

create or replace function public.admin_get_available_couriers(p_area text)
returns table(courier_profile_id uuid,full_name text,area text,current_debt_piasters bigint,debt_limit_piasters integer)
language plpgsql
stable
security definer
set search_path = ''
as $function$
begin
  if not private.is_active_admin() then raise exception 'غير مصرح بعرض المندوبين.'; end if;
  return query
  select p.id,p.full_name,p.area,
    coalesce((select sum(l.amount_piasters)::bigint from public.courier_ledger l
      where l.courier_profile_id=p.id and l.entry_type in ('platform_fee'::public.ledger_entry_type,'debt_payment'::public.ledger_entry_type,'adjustment'::public.ledger_entry_type)),0),
    ds.courier_debt_limit_piasters
  from public.profiles p
  join public.service_areas sa on sa.name=p.area and sa.is_active and sa.delivery_enabled
  cross join public.delivery_settings ds
  where p.role='courier'::public.account_role and p.courier_kind='platform' and p.is_active
    and p.area=p_area and sa.courier_model in ('platform_only','mixed') and ds.id=1
  order by p.full_name;
end;
$function$;

create or replace function public.admin_dispatch_pharmacy_order(
  p_order_id uuid,
  p_courier_profile_id uuid,
  p_stop_pharmacy_ids uuid[]
)
returns table(delivery_job_id uuid,job_status public.delivery_status)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_order public.pharmacy_orders%rowtype;
  v_courier public.profiles%rowtype;
  v_settings public.delivery_settings%rowtype;
  v_area public.service_areas%rowtype;
  v_expected integer;
  v_job_id uuid;
  v_snapshot jsonb;
begin
  if not private.is_active_admin() then raise exception 'غير مصرح بإسناد طلبات التوصيل.'; end if;
  select * into v_order from public.pharmacy_orders o
  where o.id=p_order_id and o.status='approved'::public.pharmacy_order_status and o.patient_approved_at is not null
  for update;
  if not found then raise exception 'الطلب غير موجود أو لم يوافق المريض على تقسيم الصيدليات.'; end if;
  if v_order.delivery_latitude is null or v_order.delivery_longitude is null then
    raise exception 'الطلب لا يحتوي على موقع تسليم محدد.';
  end if;
  if p_stop_pharmacy_ids is null or cardinality(p_stop_pharmacy_ids)=0
     or cardinality(p_stop_pharmacy_ids)<>(select count(distinct x) from unnest(p_stop_pharmacy_ids) x) then
    raise exception 'ترتيب محطات الصيدليات غير صالح.';
  end if;
  select count(distinct q.pharmacy_id) into v_expected from public.pharmacy_quotes q
  where q.order_id=p_order_id and q.status='accepted';
  if v_expected=0 or v_expected<>cardinality(p_stop_pharmacy_ids) then
    raise exception 'يجب إدراج كل الصيدليات التي وافق عليها المريض مرة واحدة.';
  end if;
  if exists(select 1 from unnest(p_stop_pharmacy_ids) u(id)
    where not exists(select 1 from public.pharmacy_quotes q where q.order_id=p_order_id and q.pharmacy_id=u.id and q.status='accepted')) then
    raise exception 'ترتيب المحطات يحتوي على صيدلية غير معتمدة.';
  end if;
  if exists(select 1 from public.pharmacies ph where ph.id=any(p_stop_pharmacy_ids) and (ph.latitude is null or ph.longitude is null or not ph.is_active or not ph.is_verified)) then
    raise exception 'إحدى الصيدليات المعتمدة لا تحتوي على موقع موثّق.';
  end if;
  select * into v_courier from public.profiles p
  where p.id=p_courier_profile_id and p.role='courier'::public.account_role
    and p.courier_kind='platform' and p.is_active and p.area=v_order.delivery_area;
  if not found then raise exception 'المندوب غير نشط أو لا يعمل في منطقة الطلب.'; end if;
  select * into v_area from public.service_areas sa
  where sa.name=v_order.delivery_area and sa.is_active and sa.delivery_enabled
    and sa.courier_model in ('platform_only','mixed');
  if not found then raise exception 'إعدادات المنطقة لا تسمح بمندوب منصة.'; end if;
  select * into v_settings from public.delivery_settings ds where ds.id=1;
  if not found then raise exception 'إعدادات التوصيل غير متاحة.'; end if;

  v_snapshot:=jsonb_build_object(
    'price_per_km_piasters',v_settings.price_per_km_piasters,
    'courier_share_percent',v_settings.courier_share_percent,
    'platform_share_percent',v_settings.platform_share_percent,
    'courier_debt_limit_piasters',v_settings.courier_debt_limit_piasters,
    'minimum_delivery_fee_piasters',v_settings.minimum_delivery_fee_piasters,
    'maximum_delivery_fee_piasters',v_settings.maximum_delivery_fee_piasters,
    'gps_audit_enabled',v_settings.gps_audit_enabled,
    'gps_audit_threshold_km',v_settings.gps_audit_threshold_km,
    'cash_collection_enabled',v_settings.cash_collection_enabled,
    'billing_distance_source','map'
  );
  insert into public.delivery_jobs(
    order_id,courier_profile_id,status,billing_distance_km,gps_distance_km,
    rate_per_km_piasters,courier_share_percent,platform_share_percent,
    delivery_fee_piasters,courier_share_piasters,platform_share_piasters,
    cash_collected,assigned_at,billing_distance_source,settings_snapshot
  ) values(
    p_order_id,p_courier_profile_id,'assigned'::public.delivery_status,0,null,
    v_settings.price_per_km_piasters,v_settings.courier_share_percent,v_settings.platform_share_percent,
    0,0,0,false,now(),'map',v_snapshot
  ) returning id into v_job_id;

  insert into public.delivery_stops(delivery_job_id,pharmacy_id,stop_order,address_snapshot,latitude,longitude)
  select v_job_id,ph.id,u.ordinality::integer,concat_ws(' · ',ph.name,ph.address,ph.area),ph.latitude,ph.longitude
  from unnest(p_stop_pharmacy_ids) with ordinality u(id,ordinality)
  join public.pharmacies ph on ph.id=u.id;

  update public.pharmacy_orders set status='preparing'::public.pharmacy_order_status,updated_at=now()
  where id=p_order_id;
  insert into public.notifications(recipient_profile_id,event_type,title,message,related_type,related_id)
  values(p_courier_profile_id,'delivery_job_assigned','تم إسناد طلب توصيل إليك',
    'افتح مهام التوصيل لتحديد مسارك واستلام الأصناف من الصيدليات.','delivery_job',v_job_id);
  return query select v_job_id,'assigned'::public.delivery_status;
end;
$function$;

create or replace function public.courier_get_my_delivery_jobs()
returns table(
  delivery_job_id uuid,
  order_id uuid,
  job_status public.delivery_status,
  delivery_area text,
  delivery_address text,
  delivery_latitude numeric,
  delivery_longitude numeric,
  patient_name text,
  billing_distance_km numeric,
  delivery_fee_piasters integer,
  stops jsonb
)
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare v_courier_id uuid;
begin
  select p.id into v_courier_id from public.profiles p
  where p.user_id=(select auth.uid()) and p.role='courier'::public.account_role
    and p.courier_kind='platform' and p.is_active;
  if v_courier_id is null then raise exception 'يجب تسجيل الدخول بحساب مندوب منصة نشط.'; end if;
  return query
  select j.id,o.id,j.status,o.delivery_area,o.delivery_address,o.delivery_latitude,o.delivery_longitude,
    patient.full_name,j.billing_distance_km,j.delivery_fee_piasters,
    coalesce((select jsonb_agg(jsonb_build_object(
      'stop_id',s.id,'pharmacy_id',ph.id,'name',ph.name,'address',s.address_snapshot,
      'latitude',s.latitude,'longitude',s.longitude,'stop_order',s.stop_order,'picked_up_at',s.picked_up_at
    ) order by s.stop_order) from public.delivery_stops s
      join public.pharmacies ph on ph.id=s.pharmacy_id where s.delivery_job_id=j.id),'[]'::jsonb)
  from public.delivery_jobs j
  join public.pharmacy_orders o on o.id=j.order_id
  join public.profiles patient on patient.id=o.patient_id
  where j.courier_profile_id=v_courier_id and j.status in ('assigned','in_progress','failed')
  order by j.assigned_at desc nulls last,j.created_at desc;
end;
$function$;

create or replace function public.courier_start_delivery(
  p_delivery_job_id uuid,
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
  select p.id into v_courier_id from public.profiles p
  where p.user_id=(select auth.uid()) and p.role='courier'::public.account_role
    and p.courier_kind='platform' and p.is_active;
  if v_courier_id is null then raise exception 'يجب تسجيل الدخول بحساب مندوب منصة نشط.'; end if;
  if p_start_latitude is null or p_start_longitude is null
     or p_start_latitude not between -90 and 90 or p_start_longitude not between -180 and 180
     or p_map_distance_km is null or p_map_distance_km<=0 or p_map_distance_km>1000 then
    raise exception 'موقع البداية أو مسافة الخريطة غير صالحين.';
  end if;
  select * into v_job from public.delivery_jobs j
  where j.id=p_delivery_job_id and j.courier_profile_id=v_courier_id and j.status='assigned'::public.delivery_status
  for update;
  if not found then raise exception 'مهمة التوصيل غير موجودة أو ليست مسندة إليك.'; end if;
  if exists(select 1 from public.delivery_stops s where s.delivery_job_id=v_job.id and (s.latitude is null or s.longitude is null)) then
    raise exception 'إحدى محطات الصيدليات لا تحتوي على موقع صالح.';
  end if;
  select (v_job.settings_snapshot->>'price_per_km_piasters')::integer,
         (v_job.settings_snapshot->>'courier_share_percent')::integer,
         (v_job.settings_snapshot->>'platform_share_percent')::integer,
         (v_job.settings_snapshot->>'minimum_delivery_fee_piasters')::integer,
         nullif(v_job.settings_snapshot->>'maximum_delivery_fee_piasters','')::integer,
         (v_job.settings_snapshot->>'courier_debt_limit_piasters')::integer,
         coalesce((v_job.settings_snapshot->>'gps_audit_enabled')::boolean,true)
  into v_rate,v_courier_pct,v_platform_pct,v_min,v_max,v_limit,v_gps_enabled;
  if v_rate is null or v_courier_pct is null or v_platform_pct is null or v_courier_pct+v_platform_pct<>100 then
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
    and l.entry_type in ('platform_fee'::public.ledger_entry_type,'debt_payment'::public.ledger_entry_type,'adjustment'::public.ledger_entry_type);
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
  set delivery_fee_piasters=v_fee,total_piasters=items_subtotal_piasters+v_fee,updated_at=now()
  where id=v_job.order_id;
  return query select v_job.id,'in_progress'::public.delivery_status,p_map_distance_km,v_fee;
end;
$function$;


create or replace function public.courier_record_gps_sample(
  p_delivery_job_id uuid,
  p_latitude numeric,
  p_longitude numeric
)
returns table(delivery_job_id uuid,gps_distance_km numeric)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_courier_id uuid;
  v_job public.delivery_jobs%rowtype;
  v_delta_lat double precision;
  v_delta_lon double precision;
  v_a double precision;
  v_step_km numeric;
  v_total numeric;
begin
  select p.id into v_courier_id from public.profiles p
  where p.user_id=(select auth.uid()) and p.role='courier'::public.account_role
    and p.courier_kind='platform' and p.is_active;
  if v_courier_id is null then raise exception 'يجب تسجيل الدخول بحساب مندوب منصة نشط.'; end if;
  if p_latitude is null or p_longitude is null
     or p_latitude not between -90 and 90 or p_longitude not between -180 and 180 then
    raise exception 'إحداثيات GPS غير صالحة.';
  end if;
  select * into v_job from public.delivery_jobs j
  where j.id=p_delivery_job_id and j.courier_profile_id=v_courier_id
    and j.status='in_progress'::public.delivery_status
  for update;
  if not found then raise exception 'مهمة التوصيل غير موجودة أو ليست قيد التنفيذ.'; end if;
  if coalesce((v_job.settings_snapshot->>'gps_audit_enabled')::boolean,true)=false then
    return query select v_job.id,coalesce(v_job.gps_distance_km,0); return;
  end if;
  v_step_km:=0;
  if v_job.last_gps_latitude is not null and v_job.last_gps_longitude is not null then
    v_delta_lat:=radians(p_latitude::double precision-v_job.last_gps_latitude::double precision);
    v_delta_lon:=radians(p_longitude::double precision-v_job.last_gps_longitude::double precision);
    v_a:=power(sin(v_delta_lat/2),2)+cos(radians(v_job.last_gps_latitude::double precision))
      *cos(radians(p_latitude::double precision))*power(sin(v_delta_lon/2),2);
    v_step_km:=(2*6371*asin(sqrt(least(1,greatest(0,v_a)))))::numeric;
  end if;
  if v_step_km>5 then raise exception 'قفزة GPS غير طبيعية؛ تحقق من الموقع قبل التسجيل.'; end if;
  v_total:=coalesce(v_job.gps_distance_km,0)+v_step_km;
  update public.delivery_jobs set gps_distance_km=v_total,last_gps_latitude=p_latitude,last_gps_longitude=p_longitude
  where id=v_job.id;
  return query select v_job.id,v_total;
end;
$function$;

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
  select p.id into v_courier_id from public.profiles p
  where p.user_id=(select auth.uid()) and p.role='courier'::public.account_role
    and p.courier_kind='platform' and p.is_active;
  if v_courier_id is null then raise exception 'يجب تسجيل الدخول بحساب مندوب منصة نشط.'; end if;
  if not exists(select 1 from public.delivery_jobs j where j.id=p_delivery_job_id
    and j.courier_profile_id=v_courier_id and j.status='in_progress'::public.delivery_status) then
    raise exception 'المهمة ليست قيد التنفيذ أو لا تتبع حسابك.';
  end if;
  select * into v_stop from public.delivery_stops s
  where s.id=p_stop_id and s.delivery_job_id=p_delivery_job_id for update;
  if not found then raise exception 'محطة الاستلام غير موجودة.'; end if;
  if exists(select 1 from public.delivery_stops prev
    where prev.delivery_job_id=p_delivery_job_id and prev.stop_order<v_stop.stop_order and prev.picked_up_at is null) then
    raise exception 'يجب استلام المحطة السابقة أولًا حسب ترتيب المسار.';
  end if;
  update public.delivery_stops set picked_up_at=coalesce(picked_up_at,now())
  where id=p_stop_id returning picked_up_at into v_picked;
  select not exists(select 1 from public.delivery_stops s where s.delivery_job_id=p_delivery_job_id and s.picked_up_at is null) into v_all;
  if v_all then update public.pharmacy_orders o set status='picked_up'::public.pharmacy_order_status,updated_at=now()
    from public.delivery_jobs j where j.id=p_delivery_job_id and o.id=j.order_id; end if;
  return query select p_stop_id,v_picked,v_all;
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
  v_now timestamptz:=now();
begin
  select p.id into v_courier_id from public.profiles p
  where p.user_id=(select auth.uid()) and p.role='courier'::public.account_role
    and p.courier_kind='platform' and p.is_active;
  if v_courier_id is null then raise exception 'يجب تسجيل الدخول بحساب مندوب منصة نشط.'; end if;
  select * into v_job from public.delivery_jobs j
  where j.id=p_delivery_job_id and j.courier_profile_id=v_courier_id and j.status='in_progress'::public.delivery_status
  for update;
  if not found then raise exception 'مهمة التوصيل غير موجودة أو ليست قيد التنفيذ.'; end if;
  if exists(select 1 from public.delivery_stops s where s.delivery_job_id=v_job.id and s.picked_up_at is null) then
    raise exception 'لا يمكن إنهاء التوصيل قبل استلام كل الأصناف من الصيدليات.';
  end if;
  if not coalesce(p_cash_collected,false) then raise exception 'أكد استلام المبلغ النقدي من المريض قبل إتمام التسليم.'; end if;
  if p_proof_of_delivery_path is null or char_length(p_proof_of_delivery_path)>500
     or p_proof_of_delivery_path not like (auth.uid()::text || '/delivery-proof/%')
     or not exists(select 1 from storage.objects so
       where so.bucket_id='mawedak-private-files' and so.name=p_proof_of_delivery_path
         and so.owner_id=auth.uid()::text) then
    raise exception 'ارفع صورة إثبات التسليم من حسابك قبل إتمام الطلب.';
  end if;
  if p_recipient_name is null or char_length(btrim(p_recipient_name))<2 or char_length(p_recipient_name)>120
     or p_recipient_confirmation is null or char_length(btrim(p_recipient_confirmation))<3 or char_length(p_recipient_confirmation)>500 then
    raise exception 'أدخل اسم المستلم وتأكيد التسليم.';
  end if;
  v_gps_enabled:=coalesce((v_job.settings_snapshot->>'gps_audit_enabled')::boolean,true);
  if v_gps_enabled and (v_job.gps_distance_km is null or v_job.gps_distance_km<=0) then
    raise exception 'لم تصل بيانات مسار GPS كافية للمراجعة. استمر في تشغيل الموقع أثناء التوصيل.';
  end if;
  update public.delivery_jobs
  set status='delivered'::public.delivery_status,delivered_at=v_now,
      gps_distance_km=case when v_gps_enabled then v_job.gps_distance_km else null end,
      last_gps_latitude=null,last_gps_longitude=null,
      cash_collected=true,recipient_name=btrim(p_recipient_name),
      recipient_confirmation=btrim(p_recipient_confirmation),
      proof_of_delivery_path=nullif(btrim(p_proof_of_delivery_path),'')
  where id=v_job.id;
  update public.pharmacy_orders o set status='delivered'::public.pharmacy_order_status,updated_at=v_now
  where o.id=v_job.order_id;
  if v_job.courier_share_piasters>0 then
    insert into public.courier_ledger(courier_profile_id,delivery_job_id,entry_type,amount_piasters,note,created_by)
    values(v_courier_id,v_job.id,'delivery_share'::public.ledger_entry_type,v_job.courier_share_piasters,'حصة المندوب من رسوم التوصيل',auth.uid());
  end if;
  if v_job.platform_share_piasters>0 then
    insert into public.courier_ledger(courier_profile_id,delivery_job_id,entry_type,amount_piasters,note,created_by)
    values(v_courier_id,v_job.id,'platform_fee'::public.ledger_entry_type,v_job.platform_share_piasters,'مستحق المنصة من التحصيل النقدي',auth.uid());
  end if;
  insert into public.notifications(recipient_profile_id,event_type,title,message,related_type,related_id)
  select o.patient_id,'delivery_completed','تم تسليم طلب الدواء',
    'تم تسليم طلبك بنجاح. شكرًا لاستخدام موعدك فارما.','delivery_job',v_job.id
  from public.pharmacy_orders o where o.id=v_job.order_id;
  return query select v_job.id,'delivered'::public.delivery_status,v_now;
end;
$function$;

create or replace function public.courier_report_delivery_issue(p_delivery_job_id uuid,p_reason text)
returns table(delivery_job_id uuid,job_status public.delivery_status)
language plpgsql
security definer
set search_path = ''
as $function$
declare v_courier_id uuid;
begin
  select p.id into v_courier_id from public.profiles p
  where p.user_id=(select auth.uid()) and p.role='courier'::public.account_role and p.courier_kind='platform' and p.is_active;
  if v_courier_id is null then raise exception 'يجب تسجيل الدخول بحساب مندوب منصة نشط.'; end if;
  if p_reason is null or char_length(btrim(p_reason))<5 or char_length(p_reason)>500 then raise exception 'اكتب سبب تعذر التسليم.'; end if;
  update public.delivery_jobs j set status='failed'::public.delivery_status,failure_reason=btrim(p_reason)
  where j.id=p_delivery_job_id and j.courier_profile_id=v_courier_id and j.status in ('assigned','in_progress');
  if not found then raise exception 'المهمة غير موجودة أو لا يمكن تغيير حالتها.'; end if;
  insert into public.notifications(recipient_profile_id,event_type,title,message,related_type,related_id)
  select p.id,'delivery_issue_reported','تعذر إتمام طلب توصيل',
    'أبلغ المندوب عن مشكلة في التوصيل. راجع لوحة الإدارة لاتخاذ الإجراء.','delivery_job',p_delivery_job_id
  from public.profiles p where p.role='admin'::public.account_role and p.is_active;
  return query select p_delivery_job_id,'failed'::public.delivery_status;
end;
$function$;

create or replace function public.admin_reassign_failed_delivery(p_delivery_job_id uuid,p_courier_profile_id uuid)
returns table(delivery_job_id uuid,job_status public.delivery_status)
language plpgsql
security definer
set search_path = ''
as $function$
declare v_job public.delivery_jobs%rowtype; v_courier public.profiles%rowtype;
begin
  if not private.is_active_admin() then raise exception 'غير مصرح بإعادة إسناد المهمة.'; end if;
  select * into v_job from public.delivery_jobs j where j.id=p_delivery_job_id and j.status='failed'::public.delivery_status for update;
  if not found then raise exception 'المهمة ليست في حالة تعذر التسليم.'; end if;
  if exists(select 1 from public.delivery_stops s where s.delivery_job_id=v_job.id and s.picked_up_at is not null) then
    raise exception 'تم استلام أصناف بالفعل؛ يلزم تدخل الإدارة ومراجعة حالة الأصناف قبل إعادة الإسناد.';
  end if;
  select p.* into v_courier from public.profiles p
  where p.id=p_courier_profile_id and p.role='courier'::public.account_role
    and p.courier_kind='platform' and p.is_active
    and p.area=(select o.delivery_area from public.pharmacy_orders o where o.id=v_job.order_id);
  if not found then raise exception 'المندوب الجديد غير نشط أو من منطقة مختلفة.'; end if;
  update public.delivery_jobs set courier_profile_id=p_courier_profile_id,status='assigned'::public.delivery_status,
    failure_reason=null,assigned_at=now(),billing_distance_km=0,gps_distance_km=null,
    delivery_fee_piasters=0,courier_share_piasters=0,platform_share_piasters=0,
    courier_start_latitude=null,courier_start_longitude=null,pickup_started_at=null,gps_started_at=null
  where id=p_delivery_job_id;
  update public.delivery_stops set picked_up_at=null where delivery_job_id=p_delivery_job_id;
  update public.pharmacy_orders set status='preparing'::public.pharmacy_order_status,delivery_fee_piasters=0,total_piasters=items_subtotal_piasters,updated_at=now()
  where id=v_job.order_id;
  insert into public.notifications(recipient_profile_id,event_type,title,message,related_type,related_id)
  values(p_courier_profile_id,'delivery_job_assigned','تم إسناد طلب توصيل إليك',
    'تم إسناد مهمة توصيل جديدة إليك.','delivery_job',p_delivery_job_id);
  return query select p_delivery_job_id,'assigned'::public.delivery_status;
end;
$function$;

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
declare v_debt bigint;v_payment_id uuid;
begin
  if not private.is_active_admin() then raise exception 'غير مصرح بتسجيل تحصيل مديونية المندوب.'; end if;
  if p_amount_piasters is null or p_amount_piasters<=0 then raise exception 'قيمة التحصيل يجب أن تكون أكبر من صفر.'; end if;
  if not exists(select 1 from public.profiles p where p.id=p_courier_profile_id and p.role='courier'::public.account_role) then
    raise exception 'حساب المندوب غير موجود.';
  end if;
  select coalesce(sum(l.amount_piasters),0)::bigint into v_debt
  from public.courier_ledger l
  where l.courier_profile_id=p_courier_profile_id
    and l.entry_type in ('platform_fee'::public.ledger_entry_type,'debt_payment'::public.ledger_entry_type,'adjustment'::public.ledger_entry_type);
  if p_amount_piasters>v_debt then raise exception 'قيمة التحصيل أكبر من المديونية المستحقة.'; end if;
  insert into public.courier_debt_payments(courier_profile_id,amount_piasters,received_by,reference)
  values(p_courier_profile_id,p_amount_piasters,auth.uid(),nullif(btrim(p_reference),''))
  returning id into v_payment_id;
  insert into public.courier_ledger(courier_profile_id,entry_type,amount_piasters,note,created_by)
  values(p_courier_profile_id,'debt_payment'::public.ledger_entry_type,-p_amount_piasters,'تحصيل نقدي من المندوب',auth.uid());
  return query select v_payment_id,v_debt-p_amount_piasters;
end;
$function$;


drop policy if exists delivery_proof_read_related on storage.objects;
create policy delivery_proof_read_related on storage.objects
for select to authenticated
using (
  bucket_id='mawedak-private-files'
  and exists(
    select 1 from public.delivery_jobs j
    join public.pharmacy_orders o on o.id=j.order_id
    where j.proof_of_delivery_path=objects.name
      and (
        private.is_active_admin()
        or o.patient_id in (select p.id from public.profiles p where p.user_id=(select auth.uid()))
        or j.courier_profile_id in (select p.id from public.profiles p where p.user_id=(select auth.uid()))
      )
  )
);


create or replace function public.admin_get_failed_delivery_jobs()
returns table(delivery_job_id uuid,order_id uuid,delivery_area text,failure_reason text,has_picked_stops boolean)
language plpgsql
stable
security definer
set search_path = ''
as $function$
begin
  if not private.is_active_admin() then raise exception 'غير مصرح بعرض مهام التوصيل المتعثرة.'; end if;
  return query
  select j.id,o.id,o.delivery_area,j.failure_reason,
    exists(select 1 from public.delivery_stops s where s.delivery_job_id=j.id and s.picked_up_at is not null)
  from public.delivery_jobs j
  join public.pharmacy_orders o on o.id=j.order_id
  where j.status='failed'::public.delivery_status
  order by j.created_at;
end;
$function$;

revoke insert,update,delete,truncate on public.delivery_jobs,public.delivery_stops,public.courier_ledger,public.courier_debt_payments from public,anon,authenticated;
revoke all on function public.admin_get_dispatchable_orders() from public,anon;
revoke all on function public.admin_get_failed_delivery_jobs() from public,anon;
revoke all on function public.admin_get_available_couriers(text) from public,anon;
revoke all on function public.admin_dispatch_pharmacy_order(uuid,uuid,uuid[]) from public,anon;
revoke all on function public.courier_get_my_delivery_jobs() from public,anon;
revoke all on function public.courier_start_delivery(uuid,numeric,numeric,numeric) from public,anon;
revoke all on function public.courier_record_gps_sample(uuid,numeric,numeric) from public,anon;
revoke all on function public.courier_pickup_delivery_stop(uuid,uuid) from public,anon;
revoke all on function public.courier_complete_delivery(uuid,numeric,boolean,text,text,text) from public,anon;
revoke all on function public.courier_report_delivery_issue(uuid,text) from public,anon;
revoke all on function public.admin_reassign_failed_delivery(uuid,uuid) from public,anon;
revoke all on function public.admin_record_courier_debt_payment(uuid,integer,text) from public,anon;
grant execute on function public.admin_get_dispatchable_orders() to authenticated;
grant execute on function public.admin_get_failed_delivery_jobs() to authenticated;
grant execute on function public.admin_get_available_couriers(text) to authenticated;
grant execute on function public.admin_dispatch_pharmacy_order(uuid,uuid,uuid[]) to authenticated;
grant execute on function public.courier_get_my_delivery_jobs() to authenticated;
grant execute on function public.courier_start_delivery(uuid,numeric,numeric,numeric) to authenticated;
grant execute on function public.courier_record_gps_sample(uuid,numeric,numeric) to authenticated;
grant execute on function public.courier_pickup_delivery_stop(uuid,uuid) to authenticated;
grant execute on function public.courier_complete_delivery(uuid,numeric,boolean,text,text,text) to authenticated;
grant execute on function public.courier_report_delivery_issue(uuid,text) to authenticated;
grant execute on function public.admin_reassign_failed_delivery(uuid,uuid) to authenticated;
grant execute on function public.admin_record_courier_debt_payment(uuid,integer,text) to authenticated;
