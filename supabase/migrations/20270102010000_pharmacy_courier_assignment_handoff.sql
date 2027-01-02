-- Pharmacy-courier assignment and secure pharmacy-to-platform handoff.
-- A pharmacy courier may only prepare/hand off a stop belonging to their linked pharmacy.
-- The platform courier remains responsible for the final customer delivery and cash collection.

create table if not exists public.pharmacy_couriers (
  profile_id uuid primary key references public.profiles(id) on delete restrict,
  pharmacy_id uuid not null references public.pharmacies(id) on delete restrict,
  created_by uuid not null references public.profiles(id) on delete restrict,
  created_at timestamptz not null default now(),
  constraint pharmacy_courier_one_profile_one_pharmacy unique(profile_id, pharmacy_id)
);

create index if not exists pharmacy_couriers_pharmacy_idx
  on public.pharmacy_couriers(pharmacy_id, created_at desc);

alter table public.delivery_stops
  add column if not exists pharmacy_courier_profile_id uuid references public.profiles(id) on delete restrict,
  add column if not exists pharmacy_courier_handed_off_at timestamptz;

create index if not exists delivery_stops_pharmacy_courier_pending_idx
  on public.delivery_stops(pharmacy_courier_profile_id, pharmacy_courier_handed_off_at)
  where pharmacy_courier_profile_id is not null;

alter table public.pharmacy_couriers enable row level security;

drop policy if exists pharmacy_couriers_admin_read on public.pharmacy_couriers;
create policy pharmacy_couriers_admin_read
  on public.pharmacy_couriers for select to authenticated
  using (private.is_active_admin());

drop policy if exists pharmacy_couriers_owner_read on public.pharmacy_couriers;
create policy pharmacy_couriers_owner_read
  on public.pharmacy_couriers for select to authenticated
  using (profile_id in (
    select p.id from public.profiles p
    where p.user_id=(select auth.uid()) and p.role='courier'::public.account_role
      and p.courier_kind='pharmacy' and p.is_active
  ));

drop policy if exists delivery_stops_read_assigned_pharmacy_courier on public.delivery_stops;
create policy delivery_stops_read_assigned_pharmacy_courier
  on public.delivery_stops for select to authenticated
  using (pharmacy_courier_profile_id in (
    select p.id from public.profiles p
    where p.user_id=(select auth.uid()) and p.role='courier'::public.account_role
      and p.courier_kind='pharmacy' and p.is_active
  ));

grant select on public.pharmacy_couriers to authenticated;
revoke all on public.pharmacy_couriers from anon;

create or replace function public.admin_assign_pharmacy_courier_stop(
  p_stop_id uuid,
  p_courier_profile_id uuid
)
returns table(stop_id uuid, pharmacy_courier_profile_id uuid)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_stop public.delivery_stops%rowtype;
  v_job public.delivery_jobs%rowtype;
  v_courier public.profiles%rowtype;
  v_link public.pharmacy_couriers%rowtype;
begin
  if not private.is_active_admin() then raise exception 'غير مصرح بإسناد محطة صيدلية.'; end if;
  if p_stop_id is null or p_courier_profile_id is null then raise exception 'اختر محطة ومندوبًا.'; end if;

  select * into v_stop from public.delivery_stops s where s.id=p_stop_id for update;
  if not found then raise exception 'محطة الاستلام غير موجودة.'; end if;
  select * into v_job from public.delivery_jobs j where j.id=v_stop.delivery_job_id for update;
  if not found or v_job.status not in ('assigned'::public.delivery_status,'in_progress'::public.delivery_status) then
    raise exception 'الطلب لم يعد متاحًا لإسناد محطة الصيدلية.';
  end if;
  if v_stop.picked_up_at is not null or v_stop.pharmacy_courier_handed_off_at is not null then
    raise exception 'تم استلام هذه المحطة أو تسليمها بالفعل.';
  end if;

  select * into v_courier from public.profiles p
  where p.id=p_courier_profile_id and p.role='courier'::public.account_role
    and p.courier_kind='pharmacy' and p.is_active;
  if not found then raise exception 'مندوب الصيدلية غير نشط أو غير صالح.'; end if;

  select * into v_link from public.pharmacy_couriers pc
  where pc.profile_id=v_courier.id and pc.pharmacy_id=v_stop.pharmacy_id;
  if not found then raise exception 'المندوب لا يتبع الصيدلية المسؤولة عن هذه المحطة.'; end if;

  if not exists(
    select 1 from public.pharmacy_quotes q
    where q.order_id=v_job.order_id and q.pharmacy_id=v_stop.pharmacy_id
      and q.status='accepted' and q.prepared_at is not null
  ) then raise exception 'الصيدلية لم تؤكد تجهيز الأصناف بعد.'; end if;

  update public.delivery_stops
  set pharmacy_courier_profile_id=v_courier.id, pharmacy_courier_handed_off_at=null
  where id=v_stop.id;
  return query select v_stop.id,v_courier.id;
end;
$function$;

create or replace function public.admin_set_pharmacy_courier_active(
  p_courier_profile_id uuid,
  p_is_active boolean
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if not private.is_active_admin() then raise exception 'غير مصرح بتغيير حالة مندوب الصيدلية.'; end if;
  if not exists(select 1 from public.pharmacy_couriers pc where pc.profile_id=p_courier_profile_id) then
    raise exception 'حساب مندوب الصيدلية غير مرتبط بصيدلية.';
  end if;
  if p_is_active and not exists(
    select 1 from public.pharmacy_couriers pc
    join public.pharmacies ph on ph.id=pc.pharmacy_id
    where pc.profile_id=p_courier_profile_id and ph.is_active and ph.is_verified and ph.delivery_available
  ) then raise exception 'لا يمكن تفعيل المندوب قبل تفعيل الصيدلية وتوثيقها وإتاحة التوصيل.'; end if;
  update public.profiles p
  set is_active=p_is_active
  where p.id=p_courier_profile_id and p.role='courier'::public.account_role and p.courier_kind='pharmacy';
  if not found then raise exception 'حساب مندوب الصيدلية غير موجود.'; end if;
  return true;
end;
$function$;

create or replace function public.pharmacy_courier_get_my_stops()
returns table(
  stop_id uuid,
  delivery_job_id uuid,
  order_id uuid,
  stop_order integer,
  pharmacy_name text,
  pharmacy_address text,
  pharmacy_area text,
  job_status public.delivery_status,
  handed_off_at timestamptz,
  platform_received_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare v_profile_id uuid;
begin
  select p.id into v_profile_id from public.profiles p
  where p.user_id=(select auth.uid()) and p.role='courier'::public.account_role
    and p.courier_kind='pharmacy' and p.is_active;
  if v_profile_id is null then raise exception 'يجب تسجيل الدخول بحساب مندوب صيدلية نشط.'; end if;
  return query
  select s.id,s.delivery_job_id,j.order_id,s.stop_order,ph.name,s.address_snapshot,ph.area,
    j.status,s.pharmacy_courier_handed_off_at,s.picked_up_at
  from public.delivery_stops s
  join public.delivery_jobs j on j.id=s.delivery_job_id
  join public.pharmacies ph on ph.id=s.pharmacy_id
  join public.pharmacy_couriers pc on pc.profile_id=v_profile_id and pc.pharmacy_id=s.pharmacy_id
  where s.pharmacy_courier_profile_id=v_profile_id
    and j.status in ('assigned'::public.delivery_status,'in_progress'::public.delivery_status,'failed'::public.delivery_status)
  order by j.assigned_at desc nulls last,s.stop_order;
end;
$function$;

create or replace function public.pharmacy_courier_confirm_handoff(p_stop_id uuid)
returns table(stop_id uuid,handed_off_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_profile_id uuid;
  v_stop public.delivery_stops%rowtype;
  v_job public.delivery_jobs%rowtype;
  v_at timestamptz:=now();
begin
  select p.id into v_profile_id from public.profiles p
  where p.user_id=(select auth.uid()) and p.role='courier'::public.account_role
    and p.courier_kind='pharmacy' and p.is_active;
  if v_profile_id is null then raise exception 'يجب تسجيل الدخول بحساب مندوب صيدلية نشط.'; end if;
  select * into v_stop from public.delivery_stops s
  where s.id=p_stop_id and s.pharmacy_courier_profile_id=v_profile_id
  for update;
  if not found then raise exception 'محطة الاستلام غير مسندة إلى حسابك.'; end if;
  if v_stop.picked_up_at is not null then raise exception 'مندوب المنصة أكد استلام هذه المحطة بالفعل.'; end if;
  select * into v_job from public.delivery_jobs j where j.id=v_stop.delivery_job_id for update;
  if not found or v_job.status not in ('assigned'::public.delivery_status,'in_progress'::public.delivery_status) then
    raise exception 'حالة التوصيل لا تسمح بتسليم المحطة الآن.';
  end if;
  if not exists(
    select 1 from public.pharmacy_quotes q
    where q.order_id=v_job.order_id and q.pharmacy_id=v_stop.pharmacy_id
      and q.status='accepted' and q.prepared_at is not null
  ) then raise exception 'لا يمكن التسليم قبل تأكيد تجهيز الصيدلية للأصناف.'; end if;
  update public.delivery_stops set pharmacy_courier_handed_off_at=coalesce(pharmacy_courier_handed_off_at,v_at)
  where id=v_stop.id returning pharmacy_courier_handed_off_at into v_at;
  return query select v_stop.id,v_at;
end;
$function$;

create or replace function public.guard_platform_pickup_after_pharmacy_handoff()
returns trigger
language plpgsql
set search_path = ''
as $function$
begin
  if new.picked_up_at is not null and old.picked_up_at is null
     and new.pharmacy_courier_profile_id is not null
     and new.pharmacy_courier_handed_off_at is null then
    raise exception 'مندوب الصيدلية لم يؤكد تسليم المحطة إلى مندوب المنصة بعد.';
  end if;
  return new;
end;
$function$;

drop trigger if exists delivery_stop_requires_pharmacy_handoff on public.delivery_stops;
create trigger delivery_stop_requires_pharmacy_handoff
before update of picked_up_at on public.delivery_stops
for each row execute function public.guard_platform_pickup_after_pharmacy_handoff();

revoke all on function public.admin_assign_pharmacy_courier_stop(uuid,uuid) from public,anon;
revoke all on function public.admin_set_pharmacy_courier_active(uuid,boolean) from public,anon;
revoke all on function public.pharmacy_courier_get_my_stops() from public,anon;
revoke all on function public.pharmacy_courier_confirm_handoff(uuid) from public,anon;
revoke all on function public.guard_platform_pickup_after_pharmacy_handoff() from public,anon,authenticated;

grant execute on function public.admin_assign_pharmacy_courier_stop(uuid,uuid) to authenticated;
grant execute on function public.admin_set_pharmacy_courier_active(uuid,boolean) to authenticated;
grant execute on function public.pharmacy_courier_get_my_stops() to authenticated;
grant execute on function public.pharmacy_courier_confirm_handoff(uuid) to authenticated;
