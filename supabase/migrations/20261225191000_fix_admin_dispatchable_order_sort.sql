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
