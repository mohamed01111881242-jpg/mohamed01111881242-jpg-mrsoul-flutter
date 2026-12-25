create policy notifications_admin_insert_system_alerts
on public.notifications
for insert
to authenticated
with check (
  private.is_active_admin()
  and event_type = 'system_alert'
);