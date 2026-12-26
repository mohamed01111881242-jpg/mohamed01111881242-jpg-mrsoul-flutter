#!/usr/bin/env bash
set -euo pipefail

: "${DB_URL:?DB_URL must point to the disposable local Supabase database}"

tmp_dir="$(mktemp -d)"
holder_pid=""
start_pid=""
collect_pid=""
cleanup() {
  if [[ -n "$holder_pid" ]]; then kill "$holder_pid" 2>/dev/null || true; fi
  if [[ -n "$start_pid" ]]; then kill "$start_pid" 2>/dev/null || true; fi
  if [[ -n "$collect_pid" ]]; then kill "$collect_pid" 2>/dev/null || true; fi
  rm -rf "$tmp_dir"
}
trap cleanup EXIT

courier_id="a2000000-0000-4000-8000-000000000003"
job_id="a8000000-0000-4000-8000-000000000001"
admin_user_id="a1000000-0000-4000-8000-000000000005"

psql "$DB_URL" -X -v ON_ERROR_STOP=1 -f supabase/tests/fixtures/courier_start_start_fixture.sql
psql "$DB_URL" -X -v ON_ERROR_STOP=1 -f supabase/tests/fixtures/courier_start_collection_fixture.sql

echo "Holding the courier profile row, then launching start and admin collection in separate sessions..."
PGAPPNAME=mawedak-start-collection-holder psql "$DB_URL" -X -v ON_ERROR_STOP=1 \
  -c "begin; select id from public.profiles where id='$courier_id' for update; select pg_sleep(60); commit;" \
  >"$tmp_dir/holder.log" 2>&1 &
holder_pid=$!

for _ in $(seq 1 100); do
  ready="$(psql "$DB_URL" -X -A -t -v ON_ERROR_STOP=1 \
    -c "select count(*) from pg_stat_activity where application_name='mawedak-start-collection-holder' and state='active' and query like '%pg_sleep(60)%';")"
  [[ "$ready" == "1" ]] && break
  sleep 0.1
done
[[ "${ready:-0}" == "1" ]] || { cat "$tmp_dir/holder.log"; echo "Courier lock holder failed."; exit 1; }

set +e
PGAPPNAME=mawedak-start-vs-collection psql "$DB_URL" -X -v ON_ERROR_STOP=1 \
  -c "set role service_role; select * from public.courier_start_delivery_server('$job_id','$courier_id',30.2280,31.4590,1.0);" \
  >"$tmp_dir/start.log" 2>&1 &
start_pid=$!

PGAPPNAME=mawedak-admin-collection-vs-start psql "$DB_URL" -X -v ON_ERROR_STOP=1 \
  -c "begin; set local role authenticated; select set_config('request.jwt.claim.sub','$admin_user_id',true); select * from public.admin_record_courier_debt_payment('$courier_id',100,'synthetic-start-collection-race'); commit;" \
  >"$tmp_dir/collection.log" 2>&1 &
collect_pid=$!
set -e

both_waiting=0
for _ in $(seq 1 200); do
  waiting="$(psql "$DB_URL" -X -A -t -v ON_ERROR_STOP=1 -c "
    select count(*) from pg_stat_activity
    where application_name in ('mawedak-start-vs-collection','mawedak-admin-collection-vs-start')
      and wait_event_type='Lock';")"
  if [[ "$waiting" == "2" ]]; then both_waiting=1; break; fi
  sleep 0.1
done
if [[ "$both_waiting" != "1" ]]; then
  echo "Start and collection did not both reach the courier profile lock concurrently."
  cat "$tmp_dir/start.log" "$tmp_dir/collection.log" "$tmp_dir/holder.log"
  exit 1
fi

psql "$DB_URL" -X -v ON_ERROR_STOP=1 \
  -c "select pg_terminate_backend(pid) from pg_stat_activity where application_name='mawedak-start-collection-holder' and pid<>pg_backend_pid();" >/dev/null
wait "$holder_pid" 2>/dev/null || true
holder_pid=""

set +e
wait "$start_pid"; start_status=$?
wait "$collect_pid"; collection_status=$?
set -e
start_pid=""
collect_pid=""
cat "$tmp_dir/start.log" "$tmp_dir/collection.log"

if [[ "$collection_status" -ne 0 ]]; then
  echo "Admin collection failed under concurrency."
  exit 1
fi
if [[ "$start_status" -ne 0 ]] && ! grep -Fq 'تجاوزت المديونية الحد الموحد للمندوبين' "$tmp_dir/start.log"; then
  echo "Start failed for a reason other than the expected debt-limit guard."
  exit 1
fi

echo "Checking final debt, reservation, payment count, and job state..."
psql "$DB_URL" -X -v ON_ERROR_STOP=1 <<'SQL'
do $assert$
declare
  v_debt bigint;
  v_reserved bigint;
  v_payments integer;
  v_status public.delivery_status;
begin
  select coalesce(sum(amount_piasters),0)::bigint into v_debt
  from public.courier_ledger
  where courier_profile_id='a2000000-0000-4000-8000-000000000003'
    and entry_type in ('platform_fee'::public.ledger_entry_type,'debt_payment'::public.ledger_entry_type,'adjustment'::public.ledger_entry_type);

  select coalesce(sum(platform_share_piasters),0)::bigint into v_reserved
  from public.delivery_jobs
  where courier_profile_id='a2000000-0000-4000-8000-000000000003'
    and status='in_progress'::public.delivery_status;

  select count(*) into v_payments from public.courier_debt_payments
  where courier_profile_id='a2000000-0000-4000-8000-000000000003'
    and reference='synthetic-start-collection-race';

  select status into v_status from public.delivery_jobs
  where id='a8000000-0000-4000-8000-000000000001';

  if v_payments<>1 or v_debt<>0 or v_debt+v_reserved>200 then
    raise exception 'Debt invariant failed: debt %, reserved %, payments %.',v_debt,v_reserved,v_payments;
  end if;
  if v_status not in ('assigned'::public.delivery_status,'in_progress'::public.delivery_status) then
    raise exception 'Unexpected delivery status after race: %.',v_status;
  end if;
end
$assert$;
SQL

echo "PASS: start-vs-collection serialized; exactly one collection was posted and debt plus active reservation stayed within 200 piasters."
