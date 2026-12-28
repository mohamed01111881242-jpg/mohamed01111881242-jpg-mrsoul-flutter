-- Reconstruct the hosted support-center schema for deterministic local replay.
-- Also harden message timestamps, internal-note visibility, and ticket activity guards.

create table if not exists public.support_agents (
  profile_id uuid primary key references public.profiles(id) on delete cascade,
  is_active boolean not null default true,
  can_view_all_tickets boolean not null default false,
  can_assign_tickets boolean not null default false,
  can_reply boolean not null default true,
  can_close_tickets boolean not null default false,
  can_view_patient_contact boolean not null default false,
  can_add_internal_notes boolean not null default false,
  can_manage_settings boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  created_by uuid references public.profiles(id)
);

create table if not exists public.support_tickets (
  id uuid primary key default gen_random_uuid(),
  ticket_number bigint not null unique,
  requester_profile_id uuid not null references public.profiles(id),
  assigned_agent_profile_id uuid references public.support_agents(profile_id),
  subject text not null check (char_length(subject) between 5 and 180),
  category text not null default 'other' check (category in ('booking','doctor','clinic','pharmacy','prescription','delivery','payment','account','technical','complaint','suggestion','other')),
  priority text not null default 'normal' check (priority in ('low','normal','high','urgent')),
  status text not null default 'open' check (status in ('open','in_progress','waiting_user','waiting_internal','resolved','closed')),
  related_entity_type text check (related_entity_type is null or related_entity_type in ('appointment','prescription','pharmacy_order','delivery_job','account')),
  related_entity_id uuid,
  last_message_at timestamptz not null default now(),
  resolved_at timestamptz,
  closed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  related_reference text check (related_reference is null or char_length(related_reference) <= 120)
);

-- The customer-facing support form omits ticket_number; allocate it safely at the database boundary.
-- Hosted support_tickets may already use GENERATED ALWAYS AS IDENTITY.
-- Keep a compatibility sequence for non-identity historical schemas only.
create sequence if not exists public.support_ticket_number_seq;
do $ticket_number_default$
declare
  ticket_number_is_identity boolean;
begin
  select is_identity = 'YES'
    into ticket_number_is_identity
  from information_schema.columns
  where table_schema = 'public'
    and table_name = 'support_tickets'
    and column_name = 'ticket_number';

  if not coalesce(ticket_number_is_identity, false) then
    alter sequence public.support_ticket_number_seq owned by public.support_tickets.ticket_number;
    perform setval(
      'public.support_ticket_number_seq',
      coalesce((select max(ticket_number) from public.support_tickets), 0) + 1,
      false
    );
    alter table public.support_tickets
      alter column ticket_number set default nextval('public.support_ticket_number_seq');
  end if;
end
$ticket_number_default$;

create table if not exists public.support_messages (
  id uuid primary key default gen_random_uuid(),
  ticket_id uuid not null references public.support_tickets(id) on delete cascade,
  sender_profile_id uuid not null references public.profiles(id),
  body text not null check (char_length(body) between 1 and 5000),
  is_internal_note boolean not null default false,
  created_at timestamptz not null default now()
);

create table if not exists public.support_ticket_events (
  id bigint generated always as identity primary key,
  ticket_id uuid not null references public.support_tickets(id) on delete cascade,
  actor_profile_id uuid references public.profiles(id),
  event_type text not null,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index if not exists support_tickets_agent_status_idx
  on public.support_tickets (assigned_agent_profile_id, status, updated_at desc);
create index if not exists support_tickets_queue_idx
  on public.support_tickets (status, priority, created_at);
create index if not exists support_tickets_requester_created_idx
  on public.support_tickets (requester_profile_id, created_at desc);
create index if not exists support_messages_ticket_created_idx
  on public.support_messages (ticket_id, created_at);
create index if not exists support_events_ticket_created_idx
  on public.support_ticket_events (ticket_id, created_at);

alter table public.support_agents enable row level security;
alter table public.support_tickets enable row level security;
alter table public.support_messages enable row level security;
alter table public.support_ticket_events enable row level security;

create or replace function private.current_profile_id()
returns uuid
language sql
stable
security definer
set search_path = ''
as $function$
  select p.id
  from public.profiles p
  where p.user_id = (select auth.uid())
    and p.is_active = true
  limit 1
$function$;

create or replace function private.is_active_support_agent()
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select exists (
    select 1
    from public.profiles p
    join public.support_agents sa on sa.profile_id = p.id
    where p.user_id = (select auth.uid())
      and p.role = 'support_agent'::public.account_role
      and p.is_active = true
      and sa.is_active = true
  )
$function$;

create or replace function private.support_agent_has_permission(permission_name text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select coalesce((
    select case permission_name
      when 'view_all_tickets' then sa.can_view_all_tickets
      when 'assign_tickets' then sa.can_assign_tickets
      when 'reply' then sa.can_reply
      when 'close_tickets' then sa.can_close_tickets
      when 'view_patient_contact' then sa.can_view_patient_contact
      when 'internal_notes' then sa.can_add_internal_notes
      when 'manage_settings' then sa.can_manage_settings
      else false
    end
    from public.profiles p
    join public.support_agents sa on sa.profile_id = p.id
    where p.user_id = (select auth.uid())
      and p.role = 'support_agent'::public.account_role
      and p.is_active = true
      and sa.is_active = true
    limit 1
  ), false)
$function$;

create or replace function private.can_access_support_ticket(ticket_uuid uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select exists (
    select 1
    from public.support_tickets t
    where t.id = ticket_uuid
      and (
        t.requester_profile_id = private.current_profile_id()
        or private.is_active_admin()
        or (
          private.is_active_support_agent()
          and (
            private.support_agent_has_permission('view_all_tickets')
            or private.support_agent_has_permission('assign_tickets')
            or t.assigned_agent_profile_id = private.current_profile_id()
          )
        )
      )
  )
$function$;

drop policy if exists support_agents_admin_manage on public.support_agents;
create policy support_agents_admin_manage
  on public.support_agents for all to authenticated
  using (private.is_active_admin())
  with check (
    private.is_active_admin()
    and exists (
      select 1 from public.profiles p
      where p.id = support_agents.profile_id
        and p.role = 'support_agent'::public.account_role
    )
  );

drop policy if exists support_agents_assignable_read on public.support_agents;
create policy support_agents_assignable_read
  on public.support_agents for select to authenticated
  using (
    private.is_active_support_agent()
    and private.support_agent_has_permission('assign_tickets')
    and is_active = true
  );

drop policy if exists support_agents_self_read on public.support_agents;
create policy support_agents_self_read
  on public.support_agents for select to authenticated
  using (
    profile_id = private.current_profile_id()
    and private.is_active_support_agent()
  );

drop policy if exists support_tickets_create_own on public.support_tickets;
create policy support_tickets_create_own
  on public.support_tickets for insert to authenticated
  with check (
    requester_profile_id = private.current_profile_id()
    and assigned_agent_profile_id is null
    and status = 'open'
  );

drop policy if exists support_tickets_read_participant_or_agent on public.support_tickets;
create policy support_tickets_read_participant_or_agent
  on public.support_tickets for select to authenticated
  using (
    requester_profile_id = private.current_profile_id()
    or private.is_active_admin()
    or (
      private.is_active_support_agent()
      and (
        private.support_agent_has_permission('view_all_tickets')
        or private.support_agent_has_permission('assign_tickets')
        or assigned_agent_profile_id = private.current_profile_id()
      )
    )
  );

drop policy if exists support_tickets_agent_update on public.support_tickets;
create policy support_tickets_agent_update
  on public.support_tickets for update to authenticated
  using (
    private.is_active_admin()
    or (
      private.is_active_support_agent()
      and (
        private.support_agent_has_permission('reply')
        or private.support_agent_has_permission('assign_tickets')
      )
      and (
        private.support_agent_has_permission('view_all_tickets')
        or private.support_agent_has_permission('assign_tickets')
        or assigned_agent_profile_id = private.current_profile_id()
      )
    )
  )
  with check (
    private.is_active_admin()
    or (
      private.is_active_support_agent()
      and (
        private.support_agent_has_permission('view_all_tickets')
        or private.support_agent_has_permission('assign_tickets')
        or assigned_agent_profile_id = private.current_profile_id()
      )
    )
  );

drop policy if exists support_messages_insert_allowed on public.support_messages;
create policy support_messages_insert_allowed
  on public.support_messages for insert to authenticated
  with check (
    sender_profile_id = private.current_profile_id()
    and private.can_access_support_ticket(ticket_id)
    and (
      (
        not is_internal_note
        and (
          exists (
            select 1 from public.support_tickets t
            where t.id = support_messages.ticket_id
              and t.requester_profile_id = private.current_profile_id()
          )
          or (
            private.is_active_support_agent()
            and private.support_agent_has_permission('reply')
          )
          or private.is_active_admin()
        )
      )
      or (
        is_internal_note
        and (
          private.is_active_admin()
          or (
            private.is_active_support_agent()
            and private.support_agent_has_permission('internal_notes')
          )
        )
      )
    )
  );

drop policy if exists support_messages_read_accessible on public.support_messages;
create policy support_messages_read_accessible
  on public.support_messages for select to authenticated
  using (
    private.can_access_support_ticket(ticket_id)
    and (
      not is_internal_note
      or private.is_active_admin()
      or (
        private.is_active_support_agent()
        and private.support_agent_has_permission('internal_notes')
      )
    )
  );

drop policy if exists support_events_read_accessible on public.support_ticket_events;
create policy support_events_read_accessible
  on public.support_ticket_events for select to authenticated
  using (private.can_access_support_ticket(ticket_id));

create or replace function private.stamp_support_message_created_at()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  new.created_at := clock_timestamp();
  return new;
end
$function$;

create or replace function private.guard_support_ticket_update()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if new.id is not distinct from old.id
    and new.ticket_number is not distinct from old.ticket_number
    and new.requester_profile_id is not distinct from old.requester_profile_id
    and new.assigned_agent_profile_id is not distinct from old.assigned_agent_profile_id
    and new.subject is not distinct from old.subject
    and new.category is not distinct from old.category
    and new.priority is not distinct from old.priority
    and new.status is not distinct from old.status
    and new.related_entity_type is not distinct from old.related_entity_type
    and new.related_entity_id is not distinct from old.related_entity_id
    and new.related_reference is not distinct from old.related_reference
    and new.last_message_at is not distinct from old.last_message_at
    and new.resolved_at is not distinct from old.resolved_at
    and new.closed_at is not distinct from old.closed_at
    and new.created_at is not distinct from old.created_at then
    new.updated_at := now();
    return new;
  end if;

  if pg_trigger_depth() >= 2
    and new.id is not distinct from old.id
    and new.ticket_number is not distinct from old.ticket_number
    and new.requester_profile_id is not distinct from old.requester_profile_id
    and new.assigned_agent_profile_id is not distinct from old.assigned_agent_profile_id
    and new.subject is not distinct from old.subject
    and new.category is not distinct from old.category
    and new.priority is not distinct from old.priority
    and new.status is not distinct from old.status
    and new.related_entity_type is not distinct from old.related_entity_type
    and new.related_entity_id is not distinct from old.related_entity_id
    and new.related_reference is not distinct from old.related_reference
    and new.resolved_at is not distinct from old.resolved_at
    and new.closed_at is not distinct from old.closed_at
    and new.created_at is not distinct from old.created_at
    and new.last_message_at is distinct from old.last_message_at
    and exists (
      select 1
      from public.support_messages m
      where m.ticket_id = old.id
        and m.sender_profile_id = private.current_profile_id()
        and m.created_at = new.last_message_at
        and m.is_internal_note = false
    ) then
    new.updated_at := now();
    return new;
  end if;

  if private.is_active_admin() then
    new.updated_at := now();
    return new;
  end if;

  if not private.is_active_support_agent()
    or not private.can_access_support_ticket(old.id) then
    raise exception 'Not authorized to update this support ticket';
  end if;

  if new.requester_profile_id is distinct from old.requester_profile_id
    or new.subject is distinct from old.subject
    or new.category is distinct from old.category
    or new.related_entity_type is distinct from old.related_entity_type
    or new.related_entity_id is distinct from old.related_entity_id
    or new.related_reference is distinct from old.related_reference
    or new.ticket_number is distinct from old.ticket_number
    or new.created_at is distinct from old.created_at
    or new.last_message_at is distinct from old.last_message_at
    or new.resolved_at is distinct from old.resolved_at
    or new.closed_at is distinct from old.closed_at then
    raise exception 'Protected support ticket fields cannot be changed';
  end if;

  if new.assigned_agent_profile_id is distinct from old.assigned_agent_profile_id
    and not private.support_agent_has_permission('assign_tickets') then
    raise exception 'Missing permission: assign tickets';
  end if;

  if new.status is distinct from old.status
    and not private.support_agent_has_permission('reply') then
    raise exception 'Missing permission: reply';
  end if;

  if new.priority is distinct from old.priority
    and not private.support_agent_has_permission('manage_settings') then
    raise exception 'Missing permission: change ticket priority';
  end if;

  if new.status is distinct from old.status
    and new.status in ('resolved', 'closed')
    and not private.support_agent_has_permission('close_tickets') then
    raise exception 'Missing permission: close tickets';
  end if;

  new.updated_at := now();
  if new.status = 'resolved' and old.status <> 'resolved' then
    new.resolved_at := now();
  end if;
  if new.status = 'closed' and old.status <> 'closed' then
    new.closed_at := now();
  end if;
  return new;
end
$function$;

create or replace function private.touch_support_ticket_on_message()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if not new.is_internal_note then
    update public.support_tickets
      set last_message_at = greatest(
            coalesce(support_tickets.last_message_at, new.created_at),
            new.created_at
          ),
          updated_at = now()
      where id = new.ticket_id;
  end if;

  insert into public.support_ticket_events(
    ticket_id, actor_profile_id, event_type, details
  )
  values (
    new.ticket_id,
    new.sender_profile_id,
    case when new.is_internal_note then 'internal_note_added' else 'message_added' end,
    '{}'::jsonb
  );
  return new;
end
$function$;

create or replace function private.log_support_ticket_event()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if new.id is not distinct from old.id
    and new.ticket_number is not distinct from old.ticket_number
    and new.requester_profile_id is not distinct from old.requester_profile_id
    and new.assigned_agent_profile_id is not distinct from old.assigned_agent_profile_id
    and new.subject is not distinct from old.subject
    and new.category is not distinct from old.category
    and new.priority is not distinct from old.priority
    and new.status is not distinct from old.status
    and new.related_entity_type is not distinct from old.related_entity_type
    and new.related_entity_id is not distinct from old.related_entity_id
    and new.related_reference is not distinct from old.related_reference
    and new.resolved_at is not distinct from old.resolved_at
    and new.closed_at is not distinct from old.closed_at
    and new.created_at is not distinct from old.created_at then
    return new;
  end if;

  insert into public.support_ticket_events(
    ticket_id, actor_profile_id, event_type, details
  )
  values (
    new.id,
    private.current_profile_id(),
    'ticket_updated',
    jsonb_build_object(
      'old_status', old.status,
      'new_status', new.status,
      'old_priority', old.priority,
      'new_priority', new.priority,
      'old_assignee', old.assigned_agent_profile_id,
      'new_assignee', new.assigned_agent_profile_id
    )
  );
  return new;
end
$function$;

create or replace function public.get_support_ticket_contact(p_ticket_id uuid)
returns table(full_name text, phone text)
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if not private.is_active_admin()
    and not (
      private.is_active_support_agent()
      and private.support_agent_has_permission('view_patient_contact')
      and private.can_access_support_ticket(p_ticket_id)
    ) then
    raise exception 'Not authorized to view requester contact';
  end if;

  return query
  select p.full_name, p.phone
  from public.support_tickets t
  join public.profiles p on p.id = t.requester_profile_id
  where t.id = p_ticket_id;
end
$function$;

drop trigger if exists trg_audit_support_agent_changes on public.support_agents;
create trigger trg_audit_support_agent_changes
  after insert or update or delete on public.support_agents
  for each row execute function private.audit_support_agent_changes();

drop trigger if exists trg_stamp_support_message_created_at on public.support_messages;
create trigger trg_stamp_support_message_created_at
  before insert on public.support_messages
  for each row execute function private.stamp_support_message_created_at();

drop trigger if exists trg_touch_support_ticket_on_message on public.support_messages;
create trigger trg_touch_support_ticket_on_message
  after insert on public.support_messages
  for each row execute function private.touch_support_ticket_on_message();

drop trigger if exists trg_guard_support_ticket_update on public.support_tickets;
create trigger trg_guard_support_ticket_update
  before update on public.support_tickets
  for each row execute function private.guard_support_ticket_update();

drop trigger if exists trg_log_support_ticket_event on public.support_tickets;
create trigger trg_log_support_ticket_event
  after update on public.support_tickets
  for each row execute function private.log_support_ticket_event();

grant select, insert, update, delete on public.support_agents to authenticated;
grant select, insert on public.support_messages to authenticated;
grant select on public.support_ticket_events to authenticated;
grant select, insert, update on public.support_tickets to authenticated;
grant all on public.support_agents, public.support_messages, public.support_ticket_events, public.support_tickets to service_role;
grant usage, select on sequence public.support_ticket_events_id_seq to service_role;
revoke all on sequence public.support_agent_audit_id_seq from anon, authenticated;
revoke all on sequence public.support_ticket_number_seq from anon, public;
grant usage on sequence public.support_ticket_number_seq to authenticated, service_role;

revoke all on public.support_agents, public.support_messages, public.support_ticket_events, public.support_tickets from anon, public;
revoke all on function private.current_profile_id() from public, anon;
revoke all on function private.is_active_support_agent() from public, anon;
revoke all on function private.support_agent_has_permission(text) from public, anon;
revoke all on function private.can_access_support_ticket(uuid) from public, anon;
revoke all on function private.audit_support_agent_changes() from public, anon, authenticated;
revoke all on function public.get_support_ticket_contact(uuid) from public, anon;
grant execute on function private.current_profile_id() to authenticated;
grant execute on function private.is_active_support_agent() to authenticated;
grant execute on function private.support_agent_has_permission(text) to authenticated;
grant execute on function private.can_access_support_ticket(uuid) to authenticated;
grant execute on function public.get_support_ticket_contact(uuid) to authenticated, service_role;
revoke all on function private.stamp_support_message_created_at() from public, anon, authenticated;
revoke all on function private.guard_support_ticket_update() from public, anon, authenticated;
revoke all on function private.touch_support_ticket_on_message() from public, anon, authenticated;
revoke all on function private.log_support_ticket_event() from public, anon, authenticated;
