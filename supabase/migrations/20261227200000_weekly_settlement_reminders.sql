-- Weekly settlement reminders for approved platform receivables.
-- This migration defines the scheduler function only. It does not install or enable a cron job.
-- Customers continue to pay doctors/clinics, pharmacies, and couriers directly.

alter table public.notifications
  drop constraint if exists notifications_event_type_check;

alter table public.notifications
  add constraint notifications_event_type_check
  check (event_type = any (array[
    'appointment_booked'::text,
    'appointment_requested'::text,
    'appointment_changed'::text,
    'appointment_cancelled'::text,
    'appointment_reminder'::text,
    'system_alert'::text,
    'pharmacy_quote_requested'::text,
    'pharmacy_missing_items_forwarded'::text,
    'pharmacy_split_approved'::text,
    'delivery_job_assigned'::text,
    'delivery_issue_reported'::text,
    'delivery_completed'::text,
    'follow_up_scheduled'::text,
    'follow_up_reminder'::text,
    'weekly_settlement_reminder'::text
  ]));

create or replace function public.enqueue_due_weekly_settlement_reminders()
returns integer
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_local_now timestamp without time zone;
  v_slot_time time without time zone;
  v_slot smallint;
  v_week date;
  r record;
  v_count integer := 0;
  v_amount bigint;
  v_message text;
begin
  v_local_now := timezone('Africa/Cairo', now());

  -- Thursday only; run once in the exact configured minute.
  if extract(isodow from v_local_now) <> 4 then
    return 0;
  end if;

  v_slot_time := v_local_now::time;
  v_slot := case v_slot_time
    when time '11:00' then 1
    when time '13:00' then 2
    when time '17:00' then 3
    when time '21:00' then 4
    else null
  end;
  if v_slot is null then
    return 0;
  end if;

  v_week := date_trunc('week', v_local_now)::date;

  -- Doctors (including clinic owners), pharmacies, and platform couriers.
  -- Only approved provider commissions and net courier platform fees are payable.
  for r in
    select p.id as profile_id, p.role::text as role, p.full_name
    from public.profiles p
    where p.is_active = true
      and (
        p.role in ('doctor'::public.account_role, 'pharmacy'::public.account_role)
        or (p.role = 'courier'::public.account_role and p.courier_kind = 'platform')
      )
  loop
    if r.role in ('doctor', 'pharmacy') then
      select coalesce(sum(cl.fixed_fee_piasters), 0)::bigint
      into v_amount
      from public.commission_ledger cl
      where cl.partner_profile_id = r.profile_id
        and cl.status = 'approved';
    else
      select coalesce(sum(cl.amount_piasters), 0)::bigint
      into v_amount
      from public.courier_ledger cl
      where cl.courier_profile_id = r.profile_id
        and cl.entry_type in (
          'platform_fee'::public.ledger_entry_type,
          'debt_payment'::public.ledger_entry_type,
          'adjustment'::public.ledger_entry_type
        );
    end if;

    if coalesce(v_amount, 0) > 0 then
      v_message := 'عليك مستحقات للمنصة بقيمة '
        || to_char(v_amount / 100.0, 'FM999,999,990.00')
        || ' جنيه. برجاء تسوية المديونية. لا يتم تحصيل أي مبالغ من عملائك عبر المنصة.';

      insert into public.notifications(
        recipient_profile_id, event_type, title, message, related_type, dedupe_key
      )
      values(
        r.profile_id,
        'weekly_settlement_reminder',
        'تذكير بتسوية مستحقات المنصة',
        v_message,
        'settlement',
        'weekly-settlement-' || v_week::text || '-slot-' || v_slot::text || '-' || r.profile_id::text
      )
      on conflict (dedupe_key) do nothing;

      if found then
        v_count := v_count + 1;
      end if;
    end if;
  end loop;

  return v_count;
end;
$function$;

revoke all on function public.enqueue_due_weekly_settlement_reminders() from public, anon, authenticated;
grant execute on function public.enqueue_due_weekly_settlement_reminders() to service_role;

comment on function public.enqueue_due_weekly_settlement_reminders() is
'Queues Thursday 11:00, 13:00, 17:00, and 21:00 Africa/Cairo in-app reminders for outstanding approved platform receivables. Does not collect customer funds and does not install a cron job.';
