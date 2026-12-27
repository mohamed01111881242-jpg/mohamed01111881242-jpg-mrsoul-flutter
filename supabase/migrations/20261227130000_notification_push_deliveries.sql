-- Push delivery attempts are tracked separately from in-app notification delivery.
create table if not exists public.notification_push_deliveries (
  id uuid primary key default gen_random_uuid(),
  notification_id uuid not null references public.notifications(id) on delete cascade,
  device_id uuid not null references public.notification_devices(id) on delete cascade,
  status text not null default 'pending'
    check (status in ('pending','processing','sent','failed')),
  attempt_count integer not null default 0 check (attempt_count >= 0),
  next_attempt_at timestamptz not null default now(),
  locked_at timestamptz,
  sent_at timestamptz,
  last_error text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (notification_id, device_id)
);

alter table public.notifications
  add column if not exists push_queue_checked_at timestamptz;

create index if not exists notifications_push_queue_pending_idx
  on public.notifications (scheduled_for, created_at)
  where push_queue_checked_at is null;

create index if not exists notification_push_deliveries_pending_idx
  on public.notification_push_deliveries (next_attempt_at, created_at)
  where status = 'pending';

alter table public.notification_push_deliveries enable row level security;
revoke all on public.notification_push_deliveries from anon, authenticated;
grant all on public.notification_push_deliveries to service_role;
