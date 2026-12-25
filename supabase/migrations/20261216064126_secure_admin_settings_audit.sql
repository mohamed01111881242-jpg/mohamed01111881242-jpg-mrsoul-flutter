
create or replace function public.audit_delivery_settings_changes()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  insert into public.admin_settings_audit
    (setting_table, setting_id, old_values, new_values, changed_by)
  values
    ('delivery_settings', new.id, to_jsonb(old), to_jsonb(new), auth.uid());
  return new;
end;
$$;

create policy "settings_audit_admin_insert"
on public.admin_settings_audit
for insert to authenticated
with check (
  changed_by = (select auth.uid())
  and exists (
    select 1 from public.profiles p
    where p.user_id = (select auth.uid())
      and p.role = 'admin'
      and p.is_active = true
  )
);

grant insert, select on public.admin_settings_audit to authenticated;
