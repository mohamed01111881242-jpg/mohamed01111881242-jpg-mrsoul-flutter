-- Secure pharmacy quoting, sequential missing-item forwarding, and patient split approval.
create unique index if not exists pharmacy_orders_one_active_per_prescription_idx
  on public.pharmacy_orders(prescription_id)
  where status <> 'cancelled'::public.pharmacy_order_status;

revoke insert, update, delete, truncate on table public.pharmacy_orders,
  public.pharmacy_quotes, public.pharmacy_quote_items from public, anon, authenticated;

create or replace function public.patient_request_pharmacy_delivery(
  p_prescription_id uuid,
  p_delivery_address text,
  p_delivery_area text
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
  select p.id into v_patient_id
  from public.profiles p
  where p.user_id=(select auth.uid())
    and p.role='patient'::public.account_role and p.is_active=true;
  if v_patient_id is null then raise exception 'يجب تسجيل الدخول بحساب مريض نشط.'; end if;
  if p_delivery_address is null or char_length(btrim(p_delivery_address)) < 8
     or char_length(p_delivery_address) > 500 then
    raise exception 'اكتب عنوان التوصيل بالتفصيل.';
  end if;
  if p_delivery_area is null or char_length(btrim(p_delivery_area)) < 2
     or char_length(p_delivery_area) > 100 then
    raise exception 'حدد منطقة التوصيل.';
  end if;
  if not exists (
    select 1 from public.prescriptions pr
    where pr.id=p_prescription_id and pr.patient_id=v_patient_id
      and pr.status='issued'::public.prescription_status
  ) then raise exception 'الروشتة غير موجودة أو غير صادرة لحسابك.'; end if;
  if not exists (select 1 from public.delivery_settings ds where ds.id=1 and ds.pharmacy_orders_enabled) then
    raise exception 'طلب توصيل الدواء متوقف مؤقتًا.'; end if;
  select sa.name into v_area from public.service_areas sa
  where sa.name=btrim(p_delivery_area) and sa.is_active and sa.pharmacy_orders_enabled;
  if v_area is null then raise exception 'منطقة التوصيل غير مفعلة حاليًا.'; end if;

  select ph.id,ph.name into v_pharmacy_id,v_pharmacy_name
  from public.pharmacies ph
  join public.profiles pp on pp.id=ph.profile_id
  where ph.area=v_area and ph.is_active and ph.is_verified and ph.delivery_available
    and pp.role='pharmacy'::public.account_role and pp.is_active
  order by ph.created_at,ph.id
  limit 1;
  if v_pharmacy_id is null then raise exception 'لا توجد صيدلية مفعلة تستقبل الطلبات في هذه المنطقة حاليًا.'; end if;

  insert into public.pharmacy_orders(prescription_id,patient_id,status,delivery_address,delivery_area)
  values(p_prescription_id,v_patient_id,'awaiting_quotes'::public.pharmacy_order_status,btrim(p_delivery_address),v_area)
  returning id into v_order_id;

  insert into public.pharmacy_quotes(order_id,pharmacy_id,status)
  values(v_order_id,v_pharmacy_id,'pending')
  returning id into v_quote_id;

  insert into public.pharmacy_quote_items(quote_id,prescription_item_id,available,quantity)
  select v_quote_id,pi.id,false,pi.quantity
  from public.prescription_items pi
  where pi.prescription_id=p_prescription_id
  order by pi.sort_order,pi.id;

  if not exists(select 1 from public.pharmacy_quote_items qi where qi.quote_id=v_quote_id) then
    raise exception 'الروشتة لا تحتوي على أصناف قابلة للطلب.';
  end if;

  insert into public.notifications(recipient_profile_id,event_type,title,message,related_type,related_id)
  select v_pharmacy_id,'pharmacy_quote_requested','طلب تسعير روشتة جديد',
    'لديك طلب جديد لتحديد توافر وأسعار أصناف روشتة. راجع الأصناف من حساب الصيدلية.',
    'pharmacy_order',v_order_id;

  return query select v_order_id,'awaiting_quotes'::public.pharmacy_order_status,v_pharmacy_name;
exception when unique_violation then
  raise exception 'يوجد طلب توصيل قائم لهذه الروشتة بالفعل.';
end;
$function$;

create or replace function public.pharmacy_get_my_pending_quotes()
returns table(
  quote_id uuid,
  order_id uuid,
  requested_at timestamptz,
  delivery_area text,
  items jsonb
)
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare v_pharmacy_id uuid;
begin
  select ph.id into v_pharmacy_id
  from public.profiles p
  join public.pharmacies ph on ph.profile_id=p.id
  where p.user_id=(select auth.uid()) and p.role='pharmacy'::public.account_role
    and p.is_active and ph.is_active and ph.is_verified;
  if v_pharmacy_id is null then raise exception 'يجب تسجيل الدخول بحساب صيدلية مفعّل وموثّق.'; end if;

  return query
  select q.id,o.id,o.created_at,o.delivery_area,
    coalesce(jsonb_agg(jsonb_build_object(
      'prescription_item_id',pi.id,
      'medicine_name',pi.medicine_name,
      'strength',pi.strength,
      'dosage',pi.dosage,
      'duration',pi.duration,
      'quantity',pi.quantity,
      'instructions',pi.instructions
    ) order by pi.sort_order,pi.id),'[]'::jsonb)
  from public.pharmacy_quotes q
  join public.pharmacy_orders o on o.id=q.order_id
  join public.pharmacy_quote_items qi on qi.quote_id=q.id
  join public.prescription_items pi on pi.id=qi.prescription_item_id
  where q.pharmacy_id=v_pharmacy_id and q.status='pending'
    and o.status='awaiting_quotes'::public.pharmacy_order_status
  group by q.id,o.id,o.created_at,o.delivery_area
  order by o.created_at,q.id;
end;
$function$;

create or replace function public.pharmacy_submit_quote(
  p_quote_id uuid,
  p_items jsonb
)
returns table(quote_id uuid, forwarded_items integer, order_status public.pharmacy_order_status)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_profile_id uuid;
  v_pharmacy_id uuid;
  v_order_id uuid;
  v_area text;
  v_item jsonb;
  v_item_id uuid;
  v_available boolean;
  v_price integer;
  v_expected integer;
  v_next_pharmacy_id uuid;
  v_next_name text;
  v_next_quote_id uuid;
  v_missing uuid[];
  v_forwarded integer := 0;
  v_subtotal integer;
  v_status public.pharmacy_order_status;
begin
  select p.id into v_profile_id from public.profiles p
  where p.user_id=(select auth.uid()) and p.role='pharmacy'::public.account_role and p.is_active;
  if v_profile_id is null then raise exception 'يجب تسجيل الدخول بحساب صيدلية نشط.'; end if;
  select ph.id into v_pharmacy_id from public.pharmacies ph
  where ph.profile_id=v_profile_id and ph.is_active and ph.is_verified;
  if v_pharmacy_id is null then raise exception 'الصيدلية غير مفعلة أو لم يتم توثيقها.'; end if;
  if p_items is null or jsonb_typeof(p_items)<>'array' then raise exception 'بيانات التسعير غير صالحة.'; end if;

  select q.order_id,o.delivery_area into v_order_id,v_area
  from public.pharmacy_quotes q
  join public.pharmacy_orders o on o.id=q.order_id
  where q.id=p_quote_id and q.pharmacy_id=v_pharmacy_id
    and q.status='pending' and o.status='awaiting_quotes'::public.pharmacy_order_status
  for update of q,o;
  if v_order_id is null then raise exception 'طلب التسعير غير موجود أو لم يعد متاحًا.'; end if;

  select count(*) into v_expected from public.pharmacy_quote_items qi where qi.quote_id=p_quote_id;
  if v_expected=0 or jsonb_array_length(p_items)<>v_expected
     or (select count(distinct value->>'prescription_item_id') from jsonb_array_elements(p_items))<>v_expected then
    raise exception 'يجب الرد على كل صنف مطلوب مرة واحدة فقط.';
  end if;

  for v_item in select value from jsonb_array_elements(p_items)
  loop
    if jsonb_typeof(v_item)<>'object'
       or jsonb_typeof(v_item->'available')<>'boolean'
       or nullif(v_item->>'prescription_item_id','') is null then
      raise exception 'بيانات أحد الأصناف غير مكتملة.';
    end if;
    v_item_id := (v_item->>'prescription_item_id')::uuid;
    v_available := (v_item->>'available')::boolean;
    v_price := nullif(v_item->>'unit_price_piasters','')::integer;
    if not exists(select 1 from public.pharmacy_quote_items qi where qi.quote_id=p_quote_id and qi.prescription_item_id=v_item_id) then
      raise exception 'لا يمكن تسعير صنف غير مخصص لهذا الطلب.';
    end if;
    if v_available and (v_price is null or v_price<0) then
      raise exception 'اكتب إجمالي سعر الكمية المطلوبة للصنف المتاح.';
    end if;
    if not v_available then v_price:=null; end if;
    if coalesce((v_item->>'substitution_requested')::boolean,false)
       and (nullif(btrim(v_item->>'offered_medicine_name'),'') is null
         or nullif(btrim(v_item->>'pharmacist_note'),'') is null) then
      raise exception 'البديل المقترح يحتاج اسمًا وملاحظة توضيحية.';
    end if;
    update public.pharmacy_quote_items
    set available=v_available,
        unit_price_piasters=v_price,
        offered_medicine_name=nullif(btrim(v_item->>'offered_medicine_name'),''),
        offered_strength=nullif(btrim(v_item->>'offered_strength'),''),
        substitution_requested=coalesce((v_item->>'substitution_requested')::boolean,false),
        pharmacist_note=nullif(btrim(v_item->>'pharmacist_note'),'')
    where quote_id=p_quote_id and prescription_item_id=v_item_id;
  end loop;

  select coalesce(sum(qi.unit_price_piasters),0) into v_subtotal
  from public.pharmacy_quote_items qi
  where qi.quote_id=p_quote_id and qi.available;
  update public.pharmacy_quotes q
  set status='submitted',items_subtotal_piasters=v_subtotal,submitted_at=now()
  where q.id=p_quote_id;

  select array_agg(qi.prescription_item_id order by qi.prescription_item_id) into v_missing
  from public.pharmacy_quote_items qi
  where qi.quote_id=p_quote_id and not qi.available;

  if coalesce(cardinality(v_missing),0)>0 then
    select ph.id,ph.name into v_next_pharmacy_id,v_next_name
    from public.pharmacies ph
    join public.profiles pp on pp.id=ph.profile_id
    where ph.area=v_area and ph.is_active and ph.is_verified and ph.delivery_available
      and pp.role='pharmacy'::public.account_role and pp.is_active
      and not exists(select 1 from public.pharmacy_quotes qx where qx.order_id=v_order_id and qx.pharmacy_id=ph.id)
    order by ph.created_at,ph.id limit 1;

    if v_next_pharmacy_id is not null then
      insert into public.pharmacy_quotes(order_id,pharmacy_id,status)
      values(v_order_id,v_next_pharmacy_id,'pending')
      returning id into v_next_quote_id;
      insert into public.pharmacy_quote_items(quote_id,prescription_item_id,available,quantity)
      select v_next_quote_id,pi.id,false,pi.quantity
      from public.prescription_items pi where pi.id=any(v_missing);
      v_forwarded:=cardinality(v_missing);
      insert into public.notifications(recipient_profile_id,event_type,title,message,related_type,related_id)
      values(v_next_pharmacy_id,'pharmacy_missing_items_forwarded','أصناف ناقصة محوّلة إليك',
        'تم تحويل الأصناف غير المتاحة فقط من طلب صيدلية أخرى. راجع الأصناف المخصصة لك.',
        'pharmacy_order',v_order_id);
      v_status:='awaiting_quotes'::public.pharmacy_order_status;
    else
      update public.pharmacy_orders set status='awaiting_patient_approval'::public.pharmacy_order_status,updated_at=now()
      where id=v_order_id;
      v_status:='awaiting_patient_approval'::public.pharmacy_order_status;
    end if;
  else
    update public.pharmacy_orders set status='awaiting_patient_approval'::public.pharmacy_order_status,updated_at=now()
    where id=v_order_id;
    v_status:='awaiting_patient_approval'::public.pharmacy_order_status;
  end if;

  return query select p_quote_id,v_forwarded,v_status;
end;
$function$;

create or replace function public.patient_approve_pharmacy_split(
  p_order_id uuid,
  p_quote_ids uuid[],
  p_accept_partial boolean default false
)
returns table(order_id uuid, order_status public.pharmacy_order_status, items_subtotal_piasters integer)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_patient_id uuid;
  v_prescription_id uuid;
  v_total_items integer;
  v_covered_items integer;
  v_duplicate_items integer;
  v_subtotal integer;
begin
  select p.id into v_patient_id from public.profiles p
  where p.user_id=(select auth.uid()) and p.role='patient'::public.account_role and p.is_active;
  if v_patient_id is null then raise exception 'يجب تسجيل الدخول بحساب مريض نشط.'; end if;
  if p_quote_ids is null or cardinality(p_quote_ids)=0
     or cardinality(p_quote_ids)<>(select count(distinct x) from unnest(p_quote_ids) x) then
    raise exception 'اختر عروض الصيدليات المطلوبة دون تكرار.';
  end if;

  select o.prescription_id into v_prescription_id
  from public.pharmacy_orders o
  where o.id=p_order_id and o.patient_id=v_patient_id
    and o.status='awaiting_patient_approval'::public.pharmacy_order_status
  for update;
  if v_prescription_id is null then raise exception 'الطلب غير موجود أو لم يصل لمرحلة موافقة المريض.'; end if;

  if (select count(*) from public.pharmacy_quotes q where q.id=any(p_quote_ids) and q.order_id=p_order_id and q.status='submitted')<>cardinality(p_quote_ids) then
    raise exception 'أحد عروض الصيدليات لم يعد صالحًا لهذا الطلب.';
  end if;
  if exists(
    select 1 from public.pharmacy_quote_items qi
    join public.pharmacy_quotes q on q.id=qi.quote_id
    where q.id=any(p_quote_ids) and q.order_id=p_order_id
    group by qi.prescription_item_id having count(*) filter(where qi.available)>1
  ) then raise exception 'تم اختيار أكثر من صيدلية للصنف نفسه. راجع التقسيم.'; end if;

  select count(*) into v_total_items from public.prescription_items pi where pi.prescription_id=v_prescription_id;
  select count(distinct qi.prescription_item_id) into v_covered_items
  from public.pharmacy_quote_items qi join public.pharmacy_quotes q on q.id=qi.quote_id
  where q.id=any(p_quote_ids) and q.order_id=p_order_id and qi.available;
  if v_covered_items=0 then raise exception 'لا توجد أصناف متاحة في العروض المختارة.'; end if;
  if v_covered_items<v_total_items and not coalesce(p_accept_partial,false) then
    raise exception 'بعض الأصناف غير متاحة. يمكنك قبول الأصناف المتاحة فقط بعد مراجعة النواقص.';
  end if;
  if exists(
    select 1 from public.pharmacy_quotes q
    where q.id=any(p_quote_ids) and q.order_id=p_order_id
      and not exists(select 1 from public.pharmacy_quote_items qi where qi.quote_id=q.id and qi.available)
  ) then raise exception 'لا تختَر عرض صيدلية لا يحتوي على صنف متاح.'; end if;

  update public.pharmacy_quotes q
  set status=case when q.id=any(p_quote_ids) then 'accepted' else 'rejected' end
  where q.order_id=p_order_id and q.status in ('submitted','pending');

  select coalesce(sum(q.items_subtotal_piasters),0) into v_subtotal
  from public.pharmacy_quotes q where q.id=any(p_quote_ids) and q.order_id=p_order_id and q.status='accepted';

  update public.pharmacy_orders o
  set status='approved'::public.pharmacy_order_status,
      patient_approved_at=now(),
      items_subtotal_piasters=v_subtotal,
      total_piasters=v_subtotal+o.delivery_fee_piasters,
      updated_at=now()
  where o.id=p_order_id;

  insert into public.notifications(recipient_profile_id,event_type,title,message,related_type,related_id)
  select p.id,'pharmacy_split_approved','تم اعتماد تقسيم الروشتة',
    'وافق المريض على عروض الصيدليات. الطلب جاهز لاستكمال التجهيز والتوصيل.',
    'pharmacy_order',p_order_id
  from public.profiles p where p.role='admin'::public.account_role and p.is_active;

  return query select p_order_id,'approved'::public.pharmacy_order_status,v_subtotal;
end;
$function$;

revoke all on function public.patient_request_pharmacy_delivery(uuid,text,text) from public, anon;
revoke all on function public.pharmacy_get_my_pending_quotes() from public, anon;
revoke all on function public.pharmacy_submit_quote(uuid,jsonb) from public, anon;
revoke all on function public.patient_approve_pharmacy_split(uuid,uuid[],boolean) from public, anon;
grant execute on function public.patient_request_pharmacy_delivery(uuid,text,text) to authenticated;
grant execute on function public.pharmacy_get_my_pending_quotes() to authenticated;
grant execute on function public.pharmacy_submit_quote(uuid,jsonb) to authenticated;
grant execute on function public.patient_approve_pharmacy_split(uuid,uuid[],boolean) to authenticated;
