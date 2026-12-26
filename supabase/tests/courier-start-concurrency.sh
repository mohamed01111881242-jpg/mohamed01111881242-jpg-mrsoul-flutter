#!/usr/bin/env bash
set -euo pipefail

: "${DB_URL:?DB_URL must point to the disposable local Supabase database}"

tmp_dir="$(mktemp -d)"
holder_pid=""
start_a_pid=""
start_b_pid=""

cleanup() {
  touch "$tmp_dir/release-holder" 2>/dev/null || true
  if [[ -n "$holder_pid" ]]; then kill "$holder_pid" 2>/dev/null || true; fi
  if [[ -n "$start_a_pid" ]]; then kill "$start_a_pid" 2>/dev/null || true; fi
  if [[ -n "$start_b_pid" ]]; then kill "$start_b_pid" 2>/dev/null || true; fi
  rm -rf "$tmp_dir"
}
trap cleanup EXIT

courier_id="a2000000-0000-4000-8000-000000000003"
job_a="a8000000-0000-4000-8000-000000000001"
job_b="a8000000-0000-4000-8000-000000000002"

echo "Loading synthetic courier, patient, prescriptions, orders, jobs, and pharmacy stops..."
psql "$DB_URL" -X -v ON_ERROR_STOP=1 -f supabase/tests/fixtures/courier_start_start_fixture.sql

echo "Starting a lock holder on the courier profile..."
PGAPPNAME=mawedak-courier-lock-holder psql "$DB_URL" -X -v ON_ERROR_STOP=1 \
  -c "begin; select id from public.profiles where id='$courier_id' for update; select pg_sleep(60); commit;" \
  >"$tmp_dir/holder.log" 2>&1 &
holder_pid=$!

for _ in $(seq 1 100); do
  holder_ready="$(psql "$DB_URL" -X -A -t -v ON_ERROR_STOP=1 \
    -c "select count(*) from pg_stat_activity where application_name='mawedak-courier-lock-holder' and state='active' and query like '%pg_sleep(60)%';")"
  [[ "$holder_ready" == "1" ]] && break
  sleep 0.1
done
[[ "${holder_ready:-0}" == "1" ]] || { cat "$tmp_dir/holder.log"; echo "Lock holder did not acquire the courier row."; exit 1; }

call_start() {
  local app_name="$1"
  local job_id="$2"
  local output="$3"
  PGAPPNAME="$app_name" psql "$DB_URL" -X -v ON_ERROR_STOP=1 \
    -c "set role service_role; select * from public.courier_start_delivery_server('$job_id','$courier_id',30.2280,31.4590,1.0);" \
    >"$output" 2>&1
}

echo "Launching both real server RPC calls from independent PostgreSQL sessions..."
set +e
call_start mawedak-courier-start-a "$job_a" "$tmp_dir/start-a.log" &
start_a_pid=$!
call_start mawedak-courier-start-b "$job_b" "$tmp_dir/start-b.log" &
start_b_pid=$!
set -e

both_waiting=0
for _ in $(seq 1 200); do
  waiting="$(psql "$DB_URL" -X -A -t -v ON_ERROR_STOP=1 -c "
    select count(*)
    from pg_stat_activity
    where application_name in ('mawedak-courier-start-a','mawedak-courier-start-b')
      and wait_event_type='Lock';")"
  if [[ "$waiting" == "2" ]]; then
    both_waiting=1
    break
  fi
  sleep 0.1
done

if [[ "$both_waiting" != "1" ]]; then
  echo "Both start RPC sessions did not reach the courier row lock concurrently."
  cat "$tmp_dir/start-a.log" "$tmp_dir/start-b.log" "$tmp_dir/holder.log"
  exit 1
fi

echo "Both independent sessions are blocked on the same courier row; releasing the blocker..."
psql "$DB_URL" -X -v ON_ERROR_STOP=1 \
  -c "select pg_terminate_backend(pid) from pg_stat_activity where application_name='mawedak-courier-lock-holder' and pid<>pg_backend_pid();" \
  >/dev/null
wait "$holder_pid" 2>/dev/null || true
holder_pid=""

set +e
wait "$start_a_pid"; status_a=$?
wait "$start_b_pid"; status_b=$?
set -e
start_a_pid=""
start_b_pid=""

successes=$(( (status_a == 0 ? 1 : 0) + (status_b == 0 ? 1 : 0) ))
failures=$(( (status_a != 0 ? 1 : 0) + (status_b != 0 ? 1 : 0) ))

cat "$tmp_dir/start-a.log" "$tmp_dir/start-b.log"
if [[ "$successes" -ne 1 || "$failures" -ne 1 ]]; then
  echo "Expected exactly one successful start and one debt-limit rejection; got success=$successes failure=$failures."
  exit 1
fi
if ! grep -Fq 'تجاوزت المديونية الحد الموحد للمندوبين' "$tmp_dir/start-a.log" "$tmp_dir/start-b.log"; then
  echo "The losing request did not fail with the expected shared debt-limit rejection."
  exit 1
fi

echo "Checking committed database state..."
psql "$DB_URL" -X -v ON_ERROR_STOP=1 <<'SQL'
do $assert$
declare
  v_in_progress integer;
  v_assigned integer;
  v_reserved bigint;
begin
  select count(*) filter (where status='in_progress'::public.delivery_status),
         count(*) filter (where status='assigned'::public.delivery_status),
         coalesce(sum(platform_share_piasters) filter (where status='in_progress'::public.delivery_status),0)
    into v_in_progress,v_assigned,v_reserved
  from public.delivery_jobs
  where id in (
    'a8000000-0000-4000-8000-000000000001',
    'a8000000-0000-4000-8000-000000000002'
  );

  if v_in_progress<>1 or v_assigned<>1 or v_reserved<>150 then
    raise exception 'Concurrency invariant failed: in_progress %, assigned %, reserved %.',v_in_progress,v_assigned,v_reserved;
  end if;
end
$assert$;
SQL

echo "PASS: two independent server RPC sessions produced exactly one start; the shared 200-piaster limit was not exceeded."
