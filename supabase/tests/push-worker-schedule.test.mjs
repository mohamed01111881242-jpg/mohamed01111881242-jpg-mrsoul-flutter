import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const sql = readFileSync(
  'supabase/migrations/20261231170000_schedule_protected_web_push_worker.sql',
  'utf8'
);

test('push worker schedule is gated on a strong secret in Supabase Vault', () => {
  assert.match(sql, /vault\.decrypted_secrets/i);
  assert.match(sql, /mawedak_push_worker_secret/);
  assert.match(sql, /length\(worker_secret\)\s*<\s*32/i);
  assert.match(sql, /raise notice[\s\S]*not scheduled/i);
});

test('cron calls only the protected push Edge Function and reads its secret at runtime', () => {
  assert.match(sql, /functions\/v1\/send-web-push/);
  assert.match(sql, /x-push-worker-secret/);
  assert.match(sql, /select decrypted_secret[\s\S]*mawedak_push_worker_secret/i);
  assert.match(sql, /\* \* \* \* \*/);
  assert.doesNotMatch(sql, /Bearer\s+[A-Za-z0-9._-]{20,}/i);
});

test('push cron job is idempotently replaced by its stable job name', () => {
  assert.match(sql, /cron\.unschedule[\s\S]*mawedak-send-web-push/);
  assert.match(sql, /cron\.schedule\([\s\S]*mawedak-send-web-push/);
});
