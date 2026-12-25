
create table if not exists public.notification_settings (
  id smallint primary key default 1 check (id=1),
  notifications_enabled boolean not null default true,
  appointment_alerts_enabled boolean not null default true,
  reminder_alerts_enabled boolean not null default true,
  reminder_minutes_before integer[] not null default array[1440,120,30],
  notify_patient boolean not null default true,
  notify_doctor boolean not null default true,
  notify_admin boolean not null default true,
  quiet_hours_enabled boolean not null default false,
  quiet_hours_start time not null default '22:00',
  quiet_hours_end time not null default '08:00',
  updated_at timestamptz not null default now(),
  updated_by uuid references public.profiles(id),
  constraint reminder_minutes_valid check (
    cardinality(reminder_minutes_before) between 1 and 6
    and array_position(reminder_minutes_before, null) is null
    and 0 < all(reminder_minutes_before)
    and 10080 >= all(reminder_minutes_before)
  )
);
insert into public.notification_settings(id) values(1) on conflict(id) do nothing;
alter table public.notification_settings enable row level security;
drop policy if exists notification_settings_admin_read on public.notification_settings;
create policy notification_settings_admin_read on public.notification_settings
for select to authenticated using (
  exists(select 1 from public.profiles p where p.user_id=(select auth.uid())
    and p.role='admin'::public.account_role and p.is_active=true)
);
drop policy if exists notification_settings_admin_update on public.notification_settings;
create policy notification_settings_admin_update on public.notification_settings
for update to authenticated
using (exists(select 1 from public.profiles p where p.user_id=(select auth.uid())
  and p.role='admin'::public.account_role and p.is_active=true))
with check (exists(select 1 from public.profiles p where p.user_id=(select auth.uid())
  and p.role='admin'::public.account_role and p.is_active=true));

create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  recipient_profile_id uuid not null references public.profiles(id) on delete cascade,
  event_type text not null check(event_type in ('appointment_booked','appointment_changed','appointment_cancelled','appointment_reminder','system_alert')),
  title text not null,
  message text not null,
  related_type text,
  related_id uuid,
  scheduled_for timestamptz not null default now(),
  delivered_at timestamptz,
  read_at timestamptz,
  created_at timestamptz not null default now(),
  dedupe_key text unique
);
create index if not exists notifications_recipient_unread_idx
  on public.notifications(recipient_profile_id,created_at desc) where read_at is null;
create index if not exists notifications_due_idx
  on public.notifications(scheduled_for) where delivered_at is null;
alter table public.notifications enable row level security;
drop policy if exists notifications_read_own on public.notifications;
create policy notifications_read_own on public.notifications
for select to authenticated using (
  exists(select 1 from public.profiles p where p.id=recipient_profile_id
    and p.user_id=(select auth.uid()) and p.is_active=true)
  or exists(select 1 from public.profiles p where p.user_id=(select auth.uid())
    and p.role='admin'::public.account_role and p.is_active=true)
);
drop policy if exists notifications_mark_own_read on public.notifications;
create policy notifications_mark_own_read on public.notifications
for update to authenticated using (
  exists(select 1 from public.profiles p where p.id=recipient_profile_id
    and p.user_id=(select auth.uid()) and p.is_active=true)
) with check (
  exists(select 1 from public.profiles p where p.id=recipient_profile_id
    and p.user_id=(select auth.uid()) and p.is_active=true)
);

create or replace function public.enqueue_appointment_notifications()
returns trigger language plpgsql security definer
set search_path=pg_catalog,public
as $$
declare s public.notification_settings%rowtype;
begin
  select * into s from public.notification_settings where id=1;
  if not coalesce(s.notifications_enabled,false) or not coalesce(s.appointment_alerts_enabled,false) then
    return new;
  end if;
  if tg_op='INSERT' then
    if s.notify_patient then
      insert into public.notifications(recipient_profile_id,event_type,title,message,related_type,related_id,dedupe_key)
      values(new.patient_id,'appointment_booked','تم استلام طلب الحجز',
        'تم تسجيل طلب موعدك، ويمكنك متابعة حالته من حسابك.','appointment',new.id,'appt-booked-p-'||new.id::text)
      on conflict(dedupe_key) do nothing;
    end if;
    if s.notify_doctor then
      insert into public.notifications(recipient_profile_id,event_type,title,message,related_type,related_id,dedupe_key)
      values(new.doctor_id,'appointment_booked','حجز جديد',
        'لديك طلب موعد جديد. راجع تفاصيله من حسابك.','appointment',new.id,'appt-booked-d-'||new.id::text)
      on conflict(dedupe_key) do nothing;
    end if;
  elsif old.starts_at is distinct from new.starts_at or old.status is distinct from new.status then
    if s.notify_patient then
      insert into public.notifications(recipient_profile_id,event_type,title,message,related_type,related_id,dedupe_key)
      values(new.patient_id,'appointment_changed','تحديث على موعدك',
        'تم تحديث بيانات أو حالة موعدك. راجع التفاصيل.','appointment',new.id,
        'appt-change-p-'||new.id::text||'-'||extract(epoch from clock_timestamp())::bigint::text)
      on conflict(dedupe_key) do nothing;
    end if;
    if s.notify_doctor then
      insert into public.notifications(recipient_profile_id,event_type,title,message,related_type,related_id,dedupe_key)
      values(new.doctor_id,'appointment_changed','تحديث على موعد',
        'تم تحديث بيانات أو حالة موعد في جدولك.','appointment',new.id,
        'appt-change-d-'||new.id::text||'-'||extract(epoch from clock_timestamp())::bigint::text)
      on conflict(dedupe_key) do nothing;
    end if;
  end if;
  return new;
end $$;
revoke all on function public.enqueue_appointment_notifications() from public,anon,authenticated;
drop trigger if exists appointments_enqueue_notifications on public.appointments;
create trigger appointments_enqueue_notifications
after insert or update of starts_at,status on public.appointments
for each row execute function public.enqueue_appointment_notifications();

create or replace function public.enqueue_due_appointment_reminders()
returns integer language plpgsql security definer
set search_path=pg_catalog,public
as $$
declare s public.notification_settings%rowtype; n integer:=0; r record;
begin
  select * into s from public.notification_settings where id=1;
  if not coalesce(s.notifications_enabled,false) or not coalesce(s.reminder_alerts_enabled,false) then return 0; end if;
  for r in
    select a.id,a.patient_id,a.doctor_id,a.starts_at,mins
    from public.appointments a
    cross join lateral unnest(s.reminder_minutes_before) mins
    where a.status::text not in ('cancelled','completed','no_show')
      and a.starts_at > now()
      and a.starts_at - make_interval(mins=>mins) <= now()
      and a.starts_at - make_interval(mins=>mins) > now() - interval '2 minutes'
  loop
    if s.notify_patient then
      insert into public.notifications(recipient_profile_id,event_type,title,message,related_type,related_id,dedupe_key)
      values(r.patient_id,'appointment_reminder','تذكير بموعدك',
        'متبقي '||r.mins||' دقيقة على موعدك الطبي.','appointment',r.id,
        'appt-reminder-p-'||r.id::text||'-'||r.mins::text)
      on conflict(dedupe_key) do nothing;
      if found then n:=n+1; end if;
    end if;
    if s.notify_doctor then
      insert into public.notifications(recipient_profile_id,event_type,title,message,related_type,related_id,dedupe_key)
      values(r.doctor_id,'appointment_reminder','تذكير بموعد قادم',
        'متبقي '||r.mins||' دقيقة على موعدك الطبي.','appointment',r.id,
        'appt-reminder-d-'||r.id::text||'-'||r.mins::text)
      on conflict(dedupe_key) do nothing;
      if found then n:=n+1; end if;
    end if;
  end loop;
  return n;
end $$;
revoke all on function public.enqueue_due_appointment_reminders() from public,anon,authenticated;
grant select,update on public.notification_settings to authenticated;
grant select,update on public.notifications to authenticated;
