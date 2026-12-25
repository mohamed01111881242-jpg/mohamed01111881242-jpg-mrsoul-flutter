-- Fix the admin dispatch queue query: pharmacy_quotes has submitted_at,
-- not created_at. Keep the admin-only guard and prepared-quote gate intact.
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
  if not private.is_active_admin() then
    raise exception 'غير مصرح بعرض طلبات التوصيل.';
  end if;

  return query
  select
    o.id,
    o.created_at,
    o.delivery_area,
    o.delivery_address,
    o.delivery_latitude,
    o.delivery_longitude,
    p.full_name,
    o.items_subtotal_piasters,
    coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'pharmacy_id', ph.id,
          'name', ph.name,
          'address', ph.address,
          'latitude', ph.latitude,
          'longitude', ph.longitude
        )
        order by q.submitted_at nulls last, ph.name, q.id
      )
      from public.pharmacy_quotes q
      join public.pharmacies ph on ph.id = q.pharmacy_id
      where q.order_id = o.id
        and q.status = 'accepted'
    ), '[]'::jsonb)
  from public.pharmacy_orders o
  join public.profiles p on p.id = o.patient_id
  where o.status = 'approved'::public.pharmacy_order_status
    and o.patient_approved_at is not null
    and exists (
      select 1
      from public.pharmacy_quotes q
      where q.order_id = o.id
        and q.status = 'accepted'
    )
    and not exists (
      select 1
      from public.pharmacy_quotes q
      where q.order_id = o.id
        and q.status = 'accepted'
        and q.prepared_at is null
    )
    and not exists (
      select 1
      from public.delivery_jobs j
      where j.order_id = o.id
    )
  order by o.created_at;
end;
$function$;


-- The pharmacy accepted-orders portal had the same invalid quote timestamp reference.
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
declare
  v_pharmacy_id uuid;
begin
  select ph.id into v_pharmacy_id
  from public.profiles p
  join public.pharmacies ph on ph.profile_id = p.id
  where p.user_id = (select auth.uid())
    and p.role = 'pharmacy'::public.account_role
    and p.is_active
    and ph.is_active
    and ph.is_verified;

  if v_pharmacy_id is null then
    raise exception 'يجب تسجيل الدخول بحساب صيدلية مفعّل وموثّق.';
  end if;

  return query
  select
    q.id,
    o.id,
    o.status,
    o.delivery_area,
    q.prepared_at,
    coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'medicine_name', pi.medicine_name,
          'strength', pi.strength,
          'dosage', pi.dosage,
          'duration', pi.duration,
          'quantity', pi.quantity,
          'instructions', pi.instructions,
          'available', qi.available,
          'offered_medicine_name', qi.offered_medicine_name,
          'offered_strength', qi.offered_strength,
          'unit_price_piasters', qi.unit_price_piasters
        ) order by pi.sort_order, pi.id
      )
      from public.pharmacy_quote_items qi
      join public.prescription_items pi on pi.id = qi.prescription_item_id
      where qi.quote_id = q.id
        and qi.available
    ), '[]'::jsonb)
  from public.pharmacy_quotes q
  join public.pharmacy_orders o on o.id = q.order_id
  where q.pharmacy_id = v_pharmacy_id
    and q.status = 'accepted'
    and o.status in (
      'approved'::public.pharmacy_order_status,
      'preparing'::public.pharmacy_order_status
    )
  order by o.created_at, q.submitted_at nulls last, q.id;
end;
$function$;
