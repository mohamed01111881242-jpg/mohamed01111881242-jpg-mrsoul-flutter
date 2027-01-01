-- Atomic, audited lifecycle and least-privilege controls for support staff.
create or replace function public.admin_set_support_agent_access(
  p_profile_id uuid,
  p_is_active boolean,
  p_can_view_all_tickets boolean default false,
  p_can_assign_tickets boolean default false,
  p_can_reply boolean default true,
  p_can_close_tickets boolean default false,
  p_can_view_patient_contact boolean default false,
  p_can_add_internal_notes boolean default false,
  p_can_manage_settings boolean default false
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_profile public.profiles%rowtype;
begin
  if not private.is_active_admin() then
    raise exception 'active administrator required' using errcode = '42501';
  end if;

  select * into v_profile
  from public.profiles
  where id = p_profile_id
    and role = 'support_agent'::public.account_role
  for update;

  if not found then
    raise exception 'support agent not found' using errcode = 'P0002';
  end if;

  update public.profiles
  set is_active = p_is_active
  where id = p_profile_id;

  update public.support_agents
  set is_active = p_is_active,
      can_view_all_tickets = p_can_view_all_tickets,
      can_assign_tickets = p_can_assign_tickets,
      can_reply = p_can_reply,
      can_close_tickets = p_can_close_tickets,
      can_view_patient_contact = p_can_view_patient_contact,
      can_add_internal_notes = p_can_add_internal_notes,
      can_manage_settings = p_can_manage_settings,
      updated_at = now()
  where profile_id = p_profile_id;

  if not found then
    raise exception 'support agent permissions record not found' using errcode = 'P0002';
  end if;

  return jsonb_build_object('success', true, 'profile_id', p_profile_id, 'is_active', p_is_active);
end
$function$;

revoke all on function public.admin_set_support_agent_access(uuid,boolean,boolean,boolean,boolean,boolean,boolean,boolean,boolean) from public, anon;
grant execute on function public.admin_set_support_agent_access(uuid,boolean,boolean,boolean,boolean,boolean,boolean,boolean,boolean) to authenticated;
