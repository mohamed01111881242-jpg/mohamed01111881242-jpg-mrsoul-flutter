
create unique index if not exists profiles_single_admin_idx
on public.profiles ((role))
where role = 'admin';

create or replace function public.enforce_single_admin_identity()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  account_email text;
begin
  if new.role = 'admin' then
    select lower(u.email) into account_email
    from auth.users u
    where u.id = new.user_id;

    if account_email is distinct from lower('Spedygo2@gmail.com') then
      raise exception 'Only the designated administrator account may have the admin role';
    end if;
    new.is_active := true;
  end if;
  return new;
end;
$$;

drop trigger if exists enforce_single_admin_identity_trigger on public.profiles;
create trigger enforce_single_admin_identity_trigger
before insert or update of role, user_id, is_active on public.profiles
for each row execute function public.enforce_single_admin_identity();

create or replace function public.claim_designated_admin()
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_email text;
  profile_count integer;
begin
  if auth.uid() is null then
    raise exception 'Authentication required';
  end if;

  select lower(u.email) into current_email
  from auth.users u
  where u.id = auth.uid();

  if current_email is distinct from lower('Spedygo2@gmail.com') then
    raise exception 'This account is not the designated administrator';
  end if;

  select count(*) into profile_count
  from public.profiles
  where user_id = auth.uid();

  if profile_count = 0 then
    raise exception 'Create the patient profile first, then claim administrator access';
  end if;

  update public.profiles
  set role = 'admin', is_active = true
  where user_id = auth.uid();

  return true;
end;
$$;

revoke all on function public.claim_designated_admin() from public, anon;
grant execute on function public.claim_designated_admin() to authenticated;
