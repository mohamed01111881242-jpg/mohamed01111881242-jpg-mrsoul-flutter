-- Pharmacy confirms preparation for every accepted quote before admin dispatch.
alter table public.pharmacy_quotes
  add column if not exists prepared_at timestamptz,
  add column if not exists prepared_by uuid references public.profiles(id) on delete set null;

create or replace function public.pharmacy_get_my_accepted_orders()
returns table(
  quote_id uuid,
  order_id uuid,
  order_status public.pharmacy_order_status,
  delivery_area text,
  prepared_at timestamptz,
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
  from public.profiles p join public.pharmacies ph on ph.profile_id=p.id
  where p.user_id=(select auth.uid()) and p.role='pharmacy'::public.account_role
    and p.is_active and ph.is_active and ph.is_verified;
  if v_pharmacy_id is null then raise exception 'يجب تسجيل الدخول بحساب صيدلية مفعّل وموثّق.'; end if;
  return query
  select q.id,o.id,o.status,o.delivery_area,q.prepared_at,
    coalesce((
      select jsonb_agg(jsonb_build_object(
        'medicine_name',pi.medicine_name,'strength',pi.strength,'dosage',pi.dosage,
        'duration',pi.duration,'quantity',pi.quantity,'instructions',pi.instructions,
        'available',qi.available,'offered_medicine_name',qi.offered_medicine_name,
        'offered_strength',qi.offered_strength,'unit_price_piasters',qi.unit_price_piasters
      ) order by pi.sort_order,pi.id)
      from public.pharmacy_quote_items qi join public.prescription_items pi on pi.id=qi.prescription_item_id
      where qi.quote_id=q.id and qi.available
    ),'[]'::jsonb)
  from public.pharmacy_quotes q
  join public.pharmacy_orders o on o.id=q.order_id
  where q.pharmacy_id=v_pharmacy_id and q.status='accepted'
    and o.status in ('approved'::public.pharmacy_order_status,'preparing'::public.pharmacy_order_status)
  order by o.created_at,q.created_at;
end;
$function$;

create or replace function public.pharmacy_mark_quote_ready(p_quote_id uuid)
returns table(quote_id uuid,prepared_at timestamptz,all_pharmacies_ready boolean)
language plpgsql
security definer
set search_path = ''
as $function$
declare v_profile_id uuid;v_pharmacy_id uuid;v_order_id uuid;v_prepared timestamptz;v_all boolean;
begin
  select p.id into v_profile_id from public.profiles p
  where p.user_id=(select auth.uid()) and p.role='pharmacy'::public.account_role and p.is_active;
  if v_profile_id is null then raise exception 'يجب تسجيل الدخول بحساب صيدلية نشط.'; end if;
  select ph.id into v_pharmacy_id from public.pharmacies ph
  where ph.profile_id=v_profile_id and ph.is_active and ph.is_verified;
  if v_pharmacy_id is null then raise exception 'الصيدلية غير مفعلة أو لم يتم توثيقها.'; end if;
  select q.order_id into v_order_id from public.pharmacy_quotes q
  join public.pharmacy_orders o on o.id=q.order_id
  where q.id=p_quote_id and q.pharmacy_id=v_pharmacy_id and q.status='accepted'
    and o.status in ('approved'::public.pharmacy_order_status,'preparing'::public.pharmacy_order_status)
  for update of q,o;
  if v_order_id is null then raise exception 'العرض غير معتمد أو لم يعد قابلًا للتجهيز.'; end if;
  update public.pharmacy_quotes set prepared_at=coalesce(prepared_at,now()),prepared_by=v_profile_id
  where id=p_quote_id returning prepared_at into v_prepared;
  select not exists(select 1 from public.pharmacy_quotes q
    where q.order_id=v_order_id and q.status='accepted' and q.prepared_at is null) into v_all;
  return query select p_quote_id,v_prepared,v_all;
end;
$function$;

create or replace function public.admin_get_dispatchable_orders()
returns table(
  order_id uuid,requested_at timestamptz,delivery_area text,delivery_address text,
  delivery_latitude numeric,delivery_longitude numeric,patient_name text,
  items_subtotal_piasters integer,pharmacies jsonb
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
  from public.pharmacy_orders o join public.profiles p on p.id=o.patient_id
  where o.status='approved'::public.pharmacy_order_status
    and o.patient_approved_at is not null
    and exists(select 1 from public.pharmacy_quotes q where q.order_id=o.id and q.status='accepted')
    and not exists(select 1 from public.pharmacy_quotes q where q.order_id=o.id and q.status='accepted' and q.prepared_at is null)
    and not exists(select 1 from public.delivery_jobs j where j.order_id=o.id)
  order by o.created_at;
end;
$function$;

create or replace function public.guard_delivery_job_requires_pharmacy_preparation()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if not exists(select 1 from public.pharmacy_quotes q
    where q.order_id=new.order_id and q.status='accepted')
    or exists(select 1 from public.pharmacy_quotes q
      where q.order_id=new.order_id and q.status='accepted' and q.prepared_at is null) then
    raise exception 'لا يمكن إسناد المندوب قبل تأكيد تجهيز جميع الصيدليات المعتمدة.';
  end if;
  return new;
end;
$function$;
drop trigger if exists delivery_job_requires_pharmacy_preparation on public.delivery_jobs;
create trigger delivery_job_requires_pharmacy_preparation
before insert on public.delivery_jobs
for each row execute function public.guard_delivery_job_requires_pharmacy_preparation();

create or replace function public.courier_pickup_delivery_stop(p_delivery_job_id uuid,p_stop_id uuid)
returns table(stop_id uuid,picked_up_at timestamptz,all_stops_picked boolean)
language plpgsql
security definer
set search_path = ''
as $function$
declare v_courier_id uuid;v_stop public.delivery_stops%rowtype;v_picked timestamptz;v_all boolean;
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
  if not exists(select 1 from public.delivery_jobs j
    join public.pharmacy_quotes q on q.order_id=j.order_id and q.pharmacy_id=v_stop.pharmacy_id
    where j.id=p_delivery_job_id and q.status='accepted' and q.prepared_at is not null) then
    raise exception 'الصيدلية لم تؤكد تجهيز الأصناف بعد.';
  end if;
  update public.delivery_stops set picked_up_at=coalesce(picked_up_at,now())
  where id=p_stop_id returning picked_up_at into v_picked;
  select not exists(select 1 from public.delivery_stops s where s.delivery_job_id=p_delivery_job_id and s.picked_up_at is null) into v_all;
  if v_all then update public.pharmacy_orders o set status='picked_up'::public.pharmacy_order_status,updated_at=now()
    from public.delivery_jobs j where j.id=p_delivery_job_id and o.id=j.order_id; end if;
  return query select p_stop_id,v_picked,v_all;
end;
$function$;

revoke all on function public.pharmacy_get_my_accepted_orders() from public,anon;
revoke all on function public.pharmacy_mark_quote_ready(uuid) from public,anon;
grant execute on function public.pharmacy_get_my_accepted_orders() to authenticated;
grant execute on function public.pharmacy_mark_quote_ready(uuid) to authenticated;
