
create index if not exists admin_settings_audit_changed_by_idx on public.admin_settings_audit(changed_by);
create index if not exists delivery_settings_updated_by_idx on public.delivery_settings(updated_by);
