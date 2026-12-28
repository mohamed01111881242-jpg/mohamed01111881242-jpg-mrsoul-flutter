-- Record support-agent lifecycle and permission changes without copying requester or clinical data.
-- The trigger runs with its owner privileges; authenticated clients can read audit
-- records only through the active-admin RLS policy and cannot write them directly.

create table if not exists public.support_agent_audit (
  id bigint generated always as identity primary key,
  support_agent_profile_id uuid not null references public.profiles(id) on delete restrict,
  actor_profile_id uuid references public.profiles(id) on delete set null,
  action text not null check (action in ('created','updated','deleted')),
  old_permissions jsonb not null default '{}'::jsonb,
  new_permissions jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index if not exists support_agent_audit_profile_created_idx
  on public.support_agent_audit (support_agent_profile_id, created_at desc);

alter table public.support_agent_audit enable row level security;

drop policy if exists support_agent_audit_admin_read on public.support_agent_audit;
create policy support_agent_audit_admin_read
  on public.support_agent_audit
  for select to authenticated
  using (private.is_active_admin());

revoke all on public.support_agent_audit from anon, authenticated;
grant select on public.support_agent_audit to authenticated;
grant usage, select on sequence public.support_agent_audit_id_seq to authenticated;

create or replace function private.audit_support_agent_changes()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_profile_id uuid;
  v_actor_id uuid;
  v_old jsonb := '{}'::jsonb;
  v_new jsonb := '{}'::jsonb;
begin
  if tg_op = 'DELETE' then
    v_profile_id := old.profile_id;
    v_actor_id := private.current_profile_id();
    v_old := jsonb_build_object(
      'is_active', old.is_active,
      'can_view_all_tickets', old.can_view_all_tickets,
      'can_assign_tickets', old.can_assign_tickets,
      'can_reply', old.can_reply,
      'can_close_tickets', old.can_close_tickets,
      'can_view_patient_contact', old.can_view_patient_contact,
      'can_add_internal_notes', old.can_add_internal_notes,
      'can_manage_settings', old.can_manage_settings
    );
    insert into public.support_agent_audit
      (support_agent_profile_id, actor_profile_id, action, old_permissions, new_permissions)
    values (v_profile_id, v_actor_id, 'deleted', v_old, '{}'::jsonb);
    return old;
  end if;

  v_profile_id := new.profile_id;
  v_new := jsonb_build_object(
    'is_active', new.is_active,
    'can_view_all_tickets', new.can_view_all_tickets,
    'can_assign_tickets', new.can_assign_tickets,
    'can_reply', new.can_reply,
    'can_close_tickets', new.can_close_tickets,
    'can_view_patient_contact', new.can_view_patient_contact,
    'can_add_internal_notes', new.can_add_internal_notes,
    'can_manage_settings', new.can_manage_settings
  );

  if tg_op = 'INSERT' then
    v_actor_id := coalesce(private.current_profile_id(), new.created_by);
    insert into public.support_agent_audit
      (support_agent_profile_id, actor_profile_id, action, old_permissions, new_permissions)
    values (v_profile_id, v_actor_id, 'created', '{}'::jsonb, v_new);
    return new;
  end if;

  v_actor_id := private.current_profile_id();
  v_old := jsonb_build_object(
    'is_active', old.is_active,
    'can_view_all_tickets', old.can_view_all_tickets,
    'can_assign_tickets', old.can_assign_tickets,
    'can_reply', old.can_reply,
    'can_close_tickets', old.can_close_tickets,
    'can_view_patient_contact', old.can_view_patient_contact,
    'can_add_internal_notes', old.can_add_internal_notes,
    'can_manage_settings', old.can_manage_settings
  );

  if v_old is distinct from v_new then
    insert into public.support_agent_audit
      (support_agent_profile_id, actor_profile_id, action, old_permissions, new_permissions)
    values (v_profile_id, v_actor_id, 'updated', v_old, v_new);
  end if;
  return new;
end
$function$;

-- The hosted database already has support_agents. During a clean migration replay,
-- the support-center schema is restored by a later reconciliation migration.
do $support_audit$
begin
  if to_regclass('public.support_agents') is not null then
    execute 'drop trigger if exists trg_audit_support_agent_changes on public.support_agents';
    execute 'create trigger trg_audit_support_agent_changes
      after insert or update or delete on public.support_agents
      for each row execute function private.audit_support_agent_changes()';
  end if;
end;
$support_audit$;
