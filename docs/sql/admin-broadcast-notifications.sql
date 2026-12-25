-- Applied to Supabase project fsyfuscyctoblubatcxe as migration:
-- admin_broadcast_system_notifications
-- Restricts direct notification inserts to an active admin and system_alert events.
create policy notifications_admin_insert_system_alerts
on public.notifications
for insert
to authenticated
with check (
  private.is_active_admin()
  and event_type = 'system_alert'
);
