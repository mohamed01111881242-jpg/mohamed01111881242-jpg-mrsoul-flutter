-- All seven server/trigger SECURITY DEFINER functions already have least-privilege EXECUTE ACLs.
-- Pin their search_path to empty so name resolution cannot be influenced by writable schemas.
alter function public.audit_commission_settings() set search_path = '';
alter function public.audit_notification_settings() set search_path = '';
alter function public.enqueue_appointment_notifications() set search_path = '';
alter function public.enqueue_due_appointment_reminders() set search_path = '';
alter function public.enqueue_follow_up_notice() set search_path = '';
alter function public.record_clinic_commission() set search_path = '';
alter function public.record_pharmacy_commissions() set search_path = '';
