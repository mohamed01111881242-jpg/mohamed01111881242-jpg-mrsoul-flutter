
create extension if not exists pg_cron with schema pg_catalog;
select cron.schedule(
  'mawedak-appointment-reminders',
  '* * * * *',
  'select public.enqueue_due_appointment_reminders();'
);
