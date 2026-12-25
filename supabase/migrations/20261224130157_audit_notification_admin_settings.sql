
create table if not exists public.notification_settings_audit (
 id bigint generated always as identity primary key,
 old_values jsonb,
 new_values jsonb not null,
 changed_by uuid references public.profiles(id),
 changed_at timestamptz not null default now()
);
alter table public.notification_settings_audit enable row level security;
drop policy if exists notification_settings_audit_admin_read on public.notification_settings_audit;
create policy notification_settings_audit_admin_read on public.notification_settings_audit
for select to authenticated using (
 exists(select 1 from public.profiles p where p.user_id=(select auth.uid())
 and p.role='admin'::public.account_role and p.is_active=true)
);
create or replace function public.audit_notification_settings()
returns trigger language plpgsql security definer
set search_path=pg_catalog,public
as $$
begin
 insert into public.notification_settings_audit(old_values,new_values,changed_by)
 values(to_jsonb(old),to_jsonb(new),
   (select id from public.profiles where user_id=(select auth.uid()) and role='admin'::public.account_role and is_active=true limit 1));
 new.updated_at=now();
 return new;
end $$;
revoke all on function public.audit_notification_settings() from public,anon,authenticated;
drop trigger if exists notification_settings_audit_trigger on public.notification_settings;
create trigger notification_settings_audit_trigger before update on public.notification_settings
for each row execute function public.audit_notification_settings();
grant select on public.notification_settings_audit to authenticated;
