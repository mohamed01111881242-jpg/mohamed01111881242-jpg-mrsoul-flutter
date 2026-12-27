import { readFileSync } from 'node:fs';
import test from 'node:test';
import assert from 'node:assert/strict';

const migration = readFileSync(
  'supabase/migrations/20261226130000_courier_ledger_serialization.sql',
  'utf8',
);

const functionBody = name => {
  const start = migration.indexOf(`create or replace function public.${name}(`);
  assert.notEqual(start, -1, `missing function: ${name}`);
  const next = migration.indexOf('create or replace function public.', start + 1);
  return migration.slice(start, next === -1 ? migration.length : next);
};

test('courier debt collection serializes on the courier profile before reading and writing the ledger', () => {
  const body = functionBody('admin_record_courier_debt_payment');
  const lock = body.indexOf('for update');
  const ledgerRead = body.indexOf('from public.courier_ledger');
  const paymentInsert = body.indexOf('insert into public.courier_debt_payments');
  const ledgerInsert = body.indexOf('insert into public.courier_ledger');
  assert.ok(lock !== -1 && lock < ledgerRead);
  assert.ok(ledgerRead < paymentInsert && paymentInsert < ledgerInsert);
  assert.match(body, /p\.role='courier'::public\.account_role/i);
  assert.match(body, /p_amount_piasters>v_debt/i);
  assert.match(body, /private\.is_active_admin\(\)/i);
});

test('starting a courier job reserves in-progress platform fees under the same courier lock', () => {
  const body = functionBody('courier_start_delivery_server');
  const courierLock = body.indexOf('for update');
  const jobLock = body.indexOf('for update', courierLock + 1);
  const debtRead = body.indexOf('from public.courier_ledger');
  const reserveRead = body.indexOf("j.status='in_progress'::public.delivery_status");
  const limitCheck = body.indexOf('v_debt+v_reserved+v_platform_share>v_limit');
  const jobUpdate = body.indexOf('update public.delivery_jobs');
  assert.ok(courierLock !== -1 && courierLock < jobLock);
  assert.ok(jobLock < debtRead && debtRead < reserveRead);
  assert.ok(reserveRead < limitCheck && limitCheck < jobUpdate);
  assert.match(body, /p\.courier_kind='platform'/i);
  assert.match(body, /p\.is_active/i);
  assert.match(body, /billing_distance_km=p_map_distance_km/i);
  assert.match(body, /'billing_distance_source','map'/i);
  assert.match(body, /p_map_distance_km>1000/i);
});

test('delivery completion takes the same profile-then-job lock order before posting ledger entries', () => {
  const body = functionBody('courier_complete_delivery');
  const profileLock = body.indexOf('for update');
  const jobLock = body.indexOf('for update', profileLock + 1);
  const deliveredUpdate = body.indexOf("status='delivered'::public.delivery_status");
  const ledgerWrite = body.indexOf('insert into public.courier_ledger');
  assert.ok(profileLock !== -1 && profileLock < jobLock);
  assert.ok(jobLock < deliveredUpdate && deliveredUpdate < ledgerWrite);
  assert.match(body, /p_cash_collected/i);
  assert.match(body, /p_proof_of_delivery_path/i);
  assert.match(body, /v_sample_count<2/i);
  assert.match(body, /'platform_fee'::public\.ledger_entry_type/i);
  assert.match(body, /'delivery_share'::public\.ledger_entry_type/i);
});

test('pending ledger serialization migration changes function bodies only', () => {
  assert.doesNotMatch(migration, /\b(alter\s+table|create\s+table|drop\s+table|insert\s+into\s+public\.courier_ledger)\b/i);
  assert.match(migration, /preserve the existing least-privilege grants/i);
});
