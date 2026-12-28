-- REVIEW PATCH ONLY — do not apply directly to production.
-- Intended to be incorporated into a migration created with:
--   supabase migration new support_message_ticket_touch_guard
--
-- Security note: the client must not choose message.created_at. The BEFORE
-- trigger below stamps it at the database boundary before the AFTER trigger
-- updates the parent ticket. clock_timestamp() is intentionally used instead
-- of statement_timestamp(): multi-row inserts in one transaction should not
-- receive one shared transaction timestamp.

create or replace function private.stamp_support_message_created_at()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
begin
  new.created_at := clock_timestamp();
  return new;
end
$function$;

drop trigger if exists trg_stamp_support_message_created_at on public.support_messages;
create trigger trg_stamp_support_message_created_at
before insert on public.support_messages
for each row execute function private.stamp_support_message_created_at();

create or replace function private.guard_support_ticket_update()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
begin
  -- Permit business-field-identical updates only when the conversation
  -- timestamp is also unchanged. Do not omit last_message_at.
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

  -- Narrow internal path: only last_message_at may change, and only from the
  -- nested AFTER INSERT message trigger. The row must be a customer-visible
  -- message authored by the current authenticated profile with the exact
  -- database-stamped timestamp.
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
set search_path to ''
as $function$
begin
  -- Internal staff notes are not customer-visible activity and must not
  -- change the customer's conversation ordering/last-message timestamp.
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
set search_path to ''
as $function$
begin
  -- Ignore timestamp-only touches (message activity or updated_at maintenance).
  -- Only actual ticket/business-field changes create ticket_updated events.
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
