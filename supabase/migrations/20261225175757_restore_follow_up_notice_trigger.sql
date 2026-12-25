-- Restore the follow-up notification trigger function and trigger found in
-- production but missing from the recorded historical migration statements.
-- The function is trigger-only; callers cannot execute it directly.
create or replace function public.enqueue_follow_up_notice()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
declare
  s public.notification_settings%rowtype;
begin
  if new.follow_up_at is null or new.follow_up_at <= now() then
    return new;
  end if;
  if tg_op = 'UPDATE'
     and old.follow_up_at is not distinct from new.follow_up_at
     and old.follow_up_note is not distinct from new.follow_up_note then
    return new;
  end if;

  select * into s from public.notification_settings where id = 1;
  if coalesce(s.notifications_enabled, false)
     and coalesce(s.appointment_alerts_enabled, false)
     and coalesce(s.notify_patient, false) then
    insert into public.notifications
      (recipient_profile_id, event_type, title, message, related_type, related_id, dedupe_key)
    values
      (new.patient_id, 'follow_up_scheduled', 'تم تحديد موعد متابعتك',
       'حدد الطبيب موعد متابعة لك: ' ||
       to_char(new.follow_up_at at time zone 'Africa/Cairo', 'DD/MM/YYYY HH12:MI AM') ||
       '. يمكنك مراجعة التفاصيل من حسابك.',
       'appointment', new.id,
       'follow-up-set-' || new.id::text || '-' ||
       extract(epoch from new.follow_up_at)::bigint::text)
    on conflict (dedupe_key) do nothing;
  end if;
  return new;
end
$function$;

revoke all on function public.enqueue_follow_up_notice() from public, anon, authenticated;
grant execute on function public.enqueue_follow_up_notice() to service_role;

drop trigger if exists trg_enqueue_follow_up_notice on public.appointments;
create trigger trg_enqueue_follow_up_notice
after insert or update of follow_up_at, follow_up_note on public.appointments
for each row execute function public.enqueue_follow_up_notice();
