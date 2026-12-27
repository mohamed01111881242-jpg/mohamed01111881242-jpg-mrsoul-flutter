-- Keep the notification event allowlist aligned with workflow triggers.
-- The doctor follow-up trigger emits follow_up_scheduled; without this value,
-- issuing a valid prescription with a follow-up date aborts the whole transaction.
alter table public.notifications
  drop constraint if exists notifications_event_type_check;

alter table public.notifications
  add constraint notifications_event_type_check
  check (event_type = any (array[
    'appointment_booked',
    'appointment_requested',
    'appointment_changed',
    'appointment_cancelled',
    'appointment_reminder',
    'system_alert',
    'pharmacy_quote_requested',
    'pharmacy_missing_items_forwarded',
    'pharmacy_split_approved',
    'delivery_job_assigned',
    'delivery_issue_reported',
    'delivery_completed',
    'follow_up_scheduled'
  ]::text[]));
