-- Admin-only clinic creation with an immutable audit event.
-- Deliberately creates new clinics inactive until separately reviewed and activated.
create or replace function public.admin_create_clinic(
  p_name text,
  p_address text,
  p_area text default 'العبور',
  p_phone text default null,
  p_description text default null,
  p_building_number text default null,
  p_floor_number text default null,
  p_unit_number text default null,
  p_landmark text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_actor public.profiles%rowtype;
  v_clinic_id uuid;
begin
  select * into v_actor
  from public.profiles
  where user_id = auth.uid()
    and role = 'admin'::public.account_role
    and is_active = true;

  if not found then
    raise exception 'admin_only' using errcode = '42501';
  end if;

  if nullif(btrim(p_name), '') is null then
    raise exception 'clinic_name_required' using errcode = '22023';
  end if;

  if nullif(btrim(p_address), '') is null then
    raise exception 'clinic_address_required' using errcode = '22023';
  end if;

  if nullif(btrim(coalesce(p_area, '')), '') is null then
    raise exception 'clinic_area_required' using errcode = '22023';
  end if;

  insert into public.clinics (
    name, address, area, phone, description,
    building_number, floor_number, unit_number, landmark,
    is_active
  ) values (
    btrim(p_name), btrim(p_address), btrim(p_area),
    nullif(btrim(coalesce(p_phone, '')), ''),
    nullif(btrim(coalesce(p_description, '')), ''),
    nullif(btrim(coalesce(p_building_number, '')), ''),
    nullif(btrim(coalesce(p_floor_number, '')), ''),
    nullif(btrim(coalesce(p_unit_number, '')), ''),
    nullif(btrim(coalesce(p_landmark, '')), ''),
    false
  )
  returning id into v_clinic_id;

  insert into public.admin_operations_audit (
    actor_profile_id, action, target_type, target_id, old_value, new_value
  ) values (
    v_actor.id, 'clinic_created', 'clinic', v_clinic_id, '{}'::jsonb,
    jsonb_build_object(
      'name', btrim(p_name),
      'address', btrim(p_address),
      'area', btrim(p_area),
      'is_active', false
    )
  );

  return jsonb_build_object(
    'success', true,
    'clinic_id', v_clinic_id,
    'is_active', false,
    'requires_activation_review', true
  );
end
$function$;

revoke all on function public.admin_create_clinic(text,text,text,text,text,text,text,text,text) from public;
revoke all on function public.admin_create_clinic(text,text,text,text,text,text,text,text,text) from anon;
grant execute on function public.admin_create_clinic(text,text,text,text,text,text,text,text,text) to authenticated;
