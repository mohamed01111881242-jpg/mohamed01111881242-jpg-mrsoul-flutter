-- Append-only, admin-readable audit for partner application review changes.
-- Deliberately excludes applicant PII and the contents of internal admin notes.

create table if not exists public.role_application_audit (
  id bigint generated always as identity primary key,
  application_id uuid not null references public.role_applications(id) on delete restrict,
  changed_fields text[] not null,
  old_values jsonb not null default '{}'::jsonb,
  new_values jsonb not null default '{}'::jsonb,
  actor_user_id uuid,
  changed_at timestamptz not null default now(),
  constraint role_application_audit_changed_fields_nonempty check (cardinality(changed_fields) > 0)
);

create index if not exists role_application_audit_application_changed_idx
  on public.role_application_audit (application_id, changed_at desc);

alter table public.role_application_audit enable row level security;

revoke all on table public.role_application_audit from public, anon, authenticated;
grant select on table public.role_application_audit to authenticated;
revoke all on sequence public.role_application_audit_id_seq from public, anon, authenticated;

drop policy if exists role_application_audit_admin_read on public.role_application_audit;
create policy role_application_audit_admin_read
  on public.role_application_audit
  for select
  to authenticated
  using (private.is_active_admin());

create or replace function public.audit_role_application_changes()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_fields text[] := array[]::text[];
  v_old jsonb := '{}'::jsonb;
  v_new jsonb := '{}'::jsonb;
begin
  if old.status is distinct from new.status then
    v_fields := array_append(v_fields, 'status');
    v_old := v_old || jsonb_build_object('status', old.status);
    v_new := v_new || jsonb_build_object('status', new.status);
  end if;

  if old.courier_kind is distinct from new.courier_kind then
    v_fields := array_append(v_fields, 'courier_kind');
    v_old := v_old || jsonb_build_object('courier_kind', old.courier_kind);
    v_new := v_new || jsonb_build_object('courier_kind', new.courier_kind);
  end if;

  if old.assigned_pharmacy_id is distinct from new.assigned_pharmacy_id then
    v_fields := array_append(v_fields, 'assigned_pharmacy_id');
    v_old := v_old || jsonb_build_object('assigned_pharmacy_id', old.assigned_pharmacy_id);
    v_new := v_new || jsonb_build_object('assigned_pharmacy_id', new.assigned_pharmacy_id);
  end if;

  -- Record that an internal note changed, but never copy its potentially
  -- sensitive free-text contents into the audit log.
  if old.admin_note is distinct from new.admin_note then
    v_fields := array_append(v_fields, 'admin_note');
  end if;

  if cardinality(v_fields) = 0 then
    return new;
  end if;

  insert into public.role_application_audit (
    application_id, changed_fields, old_values, new_values, actor_user_id
  ) values (
    new.id, v_fields, v_old, v_new, (select auth.uid())
  );

  return new;
end;
$function$;

revoke all on function public.audit_role_application_changes() from public, anon, authenticated;

drop trigger if exists role_application_audit_after_review_update on public.role_applications;
create trigger role_application_audit_after_review_update
  after update of status, admin_note, courier_kind, assigned_pharmacy_id
  on public.role_applications
  for each row
  execute function public.audit_role_application_changes();
