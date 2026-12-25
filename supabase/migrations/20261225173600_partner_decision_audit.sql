-- Record admin approval/rejection decisions server-side, in the same transaction as the status update.
create or replace function public.audit_role_application_decision()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
declare
  actor_profile uuid;
  audit_action text;
begin
  if new.status is distinct from old.status and new.status in ('approved','rejected') then
    select p.id into actor_profile
    from public.profiles p
    where p.user_id = auth.uid() and p.role = 'admin' and p.is_active = true;

    if actor_profile is null then
      raise exception 'تعذر تحديد مدير النظام صاحب القرار.';
    end if;

    audit_action := case when new.status = 'approved' then 'approve' else 'reject' end;
    insert into public.partner_provisioning_events(
      application_id, applicant_user_id, actor_admin_profile_id,
      action, outcome, idempotency_key, details
    ) values (
      new.id, new.user_id, actor_profile,
      audit_action, 'succeeded',
      audit_action || ':' || new.id::text || ':' || extract(epoch from new.reviewed_at)::bigint::text,
      jsonb_build_object('from_status',old.status,'to_status',new.status)
    );
  end if;
  return new;
end;
$$;

drop trigger if exists role_applications_audit_decision on public.role_applications;
create trigger role_applications_audit_decision
after update on public.role_applications
for each row execute function public.audit_role_application_decision();
revoke all on function public.audit_role_application_decision() from public, anon, authenticated;
