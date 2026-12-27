-- Use the global pharmacy-order switch and the service area's delivery switch separately.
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
  where sa.name=btrim(p_delivery_area) and sa.is_active and sa.delivery_enabled;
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
