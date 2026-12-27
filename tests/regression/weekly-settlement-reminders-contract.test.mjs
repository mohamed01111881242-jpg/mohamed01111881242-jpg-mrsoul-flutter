import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const migration = readFileSync(
  new URL("../../supabase/migrations/20261227200000_weekly_settlement_reminders.sql", import.meta.url),
  "utf8"
);
const docs = readFileSync(
  new URL("../../docs/weekly-settlement-reminders.md", import.meta.url),
  "utf8"
);

test("weekly settlement reminders use the approved Thursday Cairo schedule", () => {
  for (const time of ["11:00", "13:00", "17:00", "21:00"]) {
    assert.ok(migration.includes(`time '${time}'`));
    assert.ok(docs.includes(time));
  }
  assert.match(migration, /Africa\/Cairo/);
  assert.match(migration, /extract\(isodow from v_local_now\) <> 4/);
});

test("reminders cover provider commissions and platform courier balances only", () => {
  assert.match(migration, /cl\.status = 'approved'/);
  assert.match(migration, /'platform_fee'::public\.ledger_entry_type/);
  assert.match(migration, /'debt_payment'::public\.ledger_entry_type/);
  assert.match(migration, /'adjustment'::public\.ledger_entry_type/);
  assert.match(migration, /p\.role in \('doctor'::public\.account_role, 'pharmacy'::public\.account_role\)/);
  assert.match(migration, /p\.courier_kind = 'platform'/);
});

test("reminders are deduplicated and never collect customer funds", () => {
  assert.match(migration, /on conflict \(dedupe_key\) do nothing/i);
  assert.match(migration, /weekly-settlement-/);
  assert.match(migration, /لا يتم تحصيل أي مبالغ من عملائك عبر المنصة/);
  assert.match(migration, /revoke all on function public\.enqueue_due_weekly_settlement_reminders\(\) from public, anon, authenticated/i);
  assert.match(migration, /does not install a cron job/i);
  assert.match(docs, /does \*\*not\*\* create or enable a cron job/);
});

test("clinic owners are covered through their doctor profile and no clinic role is assumed", () => {
  assert.match(migration, /Doctors \(including clinic owners\)/);
  assert.match(migration, /p\.role in \('doctor'::public\.account_role, 'pharmacy'::public\.account_role\)/);
  assert.doesNotMatch(migration, /'clinic'::public\.account_role/);
});

test("reminder queue does not write financial ledgers or collect customer money", () => {
  assert.doesNotMatch(migration, /insert\s+into\s+public\.(commission_ledger|courier_ledger|partner_commission_receipts|courier_debt_payments)/i);
  assert.doesNotMatch(migration, /update\s+public\.(commission_ledger|courier_ledger)/i);
  assert.match(migration, /insert\s+into\s+public\.notifications/i);
});
