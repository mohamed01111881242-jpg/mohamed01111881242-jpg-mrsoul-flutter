#!/usr/bin/env bash
set -euo pipefail

: "${DB_URL:?DB_URL must point to the disposable local Supabase database}"

tmp_dir="$(mktemp -d)"
holder_pid=""
start_pid=""
complete_pid=""
cleanup() {
  if [[ -n "$holder_pid" ]]; then kill "$holder_pid" 2>/dev/null || true; fi
  if [[ -n "$start_pid" ]]; then kill "$start_pid" 2>/dev/null || true; fi
  if [[ -n "$complete_pid" ]]; then kill "$complete_pid" 2>/dev/null || true; fi
  rm -rf "$tmp_dir"
}
trap cleanup EXIT

courier_id="a2000000-0000-4000-8000-000000000003"
courier_user_id="a1000000-0000-4000-8000-000000000003"
job_a="a8000000-0000-4000-8000-000000000001"
job_b="a8000000-0000-4000-8000-000000000002"
proof_path="$courier_user_id/delivery-proof/synthetic-completion.jpg"

psql "$DB_URL" -X -v ON_ERROR_STOP=1 -f supabase/tests/fixtures/courier_start_start_fixture.sql
psql "$DB_URL" -X -v ON_ERROR_STOP=1 -f supabase/tests/fixtures/courier_start_completion_fixture.sql

echo "Holding the courier profile row, then launching start and completion in separate sessions..."
PGAPPNAME=mawedak-start-completion-holder psql "$DB_URL" -X -v ON_ERROR_STOP=1 \
  -c "begin; select id from public.profiles where id='$courier_id' for update; select pg_sleep(60); commit;" \
  >"$tmp_dir/holder.log" 2>&1 &
holder_pid=$!

for _ in $(seq 1 100); do
  ready="$(psql "$DB_URL" -X -A -t -v ON_ERROR_STOP=1 \
    -c "select count(*) from pg_stat_activity where application_name='mawedak-start-completion-holder' and state='active' and query like '%pg_sleep(60)%';")"
  [[ "$ready" == "1" ]] && break
  sleep 0.1
done
[[ "${ready:-0}" == "1" ]] || { cat "$tmp_dir/holder.log"; echo "Courier lock holder failed."; exit 1; }

set +e
PGAPPNAME=mawedak-start-vs-completion psql "$DB_URL" -X -v ON_ERROR_STOP=1 \
  -c "set role service_role; select * from public.courier_start_delivery_server('$job_b','$courier_id',30.2280,31.4590,1.0);" \
  >"$tmp_dir/start.log" 2>&1 &
start_pid=$!

PGAPPNAME=mawedak-completion-vs-start psql "$DB_URL" -X -v ON_ERROR_STOP=1 \
  -c "begin; set local role authenticated; select set_config('request.jwt.claim.sub','$courier_user_id',true); select * from public.courier_complete_delivery('$job_a',0.5,true,'Synthetic Recipient','Synthetic handoff confirmation','$proof_path'); commit;" \
  >"$tmp_dir/completion.log" 2>&1 &
complete_pid=$!
set -e

both_waiting=0
for _ in $(seq 1 200); do
  waiting="$(psql "$DB_URL" -X -A -t -v ON_ERROR_STOP=1 -c "
    select count(*) from pg_stat_activity
    where application_name in ('mawedak-start-vs-completion','mawedak-completion-vs-start')
      and wait_event_type='Lock';")"
  if [[ "$waiting" == "2" ]]; then both_waiting=1; break; fi
  sleep 0.1
done
if [[ "$both_waiting" != "1" ]]; then
  echo "Start and completion did not both reach the courier profile lock concurrently."
  cat "$tmp_dir/start.log" "$tmp_dir/completion.log" "$tmp_dir/holder.log"
  exit 1
fi

psql "$DB_URL" -X -v ON_ERROR_STOP=1 \
  -c "select pg_terminate_backend(pid) from pg_stat_activity where application_name='mawedak-start-completion-holder' and pid<>pg_backend_pid();" >/dev/null
wait "$holder_pid" 2>/dev/null || true
holder_pid=""

set +e
wait "$start_pid"; start_status=$?
wait "$complete_pid"; completion_status=$?
set -e
start_pid=""
complete_pid=""
cat "$tmp_dir/start.log" "$tmp_dir/completion.log"

if [[ "$completion_status" -ne 0 ]]; then
  echo "Completion failed under concurrency."
  exit 1
fi
if [[ "$start_status" -eq 0 ]] || ! grep -Fq 'تجاوزت المديونية الحد الموحد للمندوبين' "$tmp_dir/start.log"; then
  echo "The competing start must be rejected by the debt limit after accounting for either the in-progress reservation or the posted platform fee."
  exit 1
fi

echo "Checking final ledger entries, delivery states, and debt ceiling..."
psql "$DB_URL" -X -v ON_ERROR_STOP=1 <<'SQL'
do $assert$
declare
  v_debt bigint;
  v_reserved bigint;
  v_delivery_share integer;
  v_platform_fee integer;
  v_a_status public.delivery_status;
  v_b_status public.delivery_status;
begin
  select coalesce(sum(amount_piasters),0)::bigint into v_debt
  from public.courier_ledger
  where courier_profile_id='a2000000-0000-4000-8000-000000000003'
    and entry_type in ('platform_fee'::public.ledger_entry_type,'debt_payment'::public.ledger_entry_type,'adjustment'::public.ledger_entry_type);
  select coalesce(sum(platform_share_piasters),0)::bigint into v_reserved
  from public.delivery_jobs
  where courier_profile_id='a2000000-0000-4000-8000-000000000003'
    and status='in_progress'::public.delivery_status;
  select count(*) into v_delivery_share from public.courier_ledger
  where delivery_job_id='a8000000-0000-4000-8000-000000000001'
    and entry_type='delivery_share'::public.ledger_entry_type and amount_piasters=850;
  select count(*) into v_platform_fee from public.courier_ledger
  where delivery_job_id='a8000000-0000-4000-8000-000000000001'
    and entry_type='platform_fee'::public.ledger_entry_type and amount_piasters=150;
  select status into v_a_status from public.delivery_jobs where id='a8000000-0000-4000-8000-000000000001';
  select status into v_b_status from public.delivery_jobs where id='a8000000-0000-4000-8000-000000000002';

  if v_a_status<>'delivered'::public.delivery_status or v_b_status<>'assigned'::public.delivery_status then
    raise exception 'Unexpected final job states: A %, B %.',v_a_status,v_b_status;
  end if;
  if v_delivery_share<>1 or v_platform_fee<>1 then
    raise exception 'Completion ledger entries must each be posted exactly once; delivery share %, platform fee %.',v_delivery_share,v_platform_fee;
  end if;
  if v_debt<>150 or v_reserved<>0 or v_debt+v_reserved>200 then
    raise exception 'Debt invariant failed: debt %, reserved %.',v_debt,v_reserved;
  end if;
end
$assert$;
SQL

echo "PASS: completion posted each ledger entry once; concurrent start was rejected and the shared debt limit stayed within 200 piasters."
