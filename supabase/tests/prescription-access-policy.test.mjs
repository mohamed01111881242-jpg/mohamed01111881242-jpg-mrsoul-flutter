import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const migration = readFileSync(
  'supabase/migrations/20261231150000_require_active_participants_for_prescription_reads.sql',
  'utf8'
);

test('prescription read policies require authenticated active patient or doctor ownership', () => {
  assert.match(migration, /create policy prescriptions_read_parties[\s\S]*?for select\s+to authenticated/i);
  assert.match(migration, /p\.user_id\s*=\s*\(select auth\.uid\(\)\)/i);
  assert.match(migration, /p\.role\s*=\s*'patient'::public\.account_role/i);
  assert.match(migration, /p\.is_active\s*=\s*true/i);
  assert.match(migration, /d\.user_id\s*=\s*\(select auth\.uid\(\)\)/i);
  assert.match(migration, /d\.role\s*=\s*'doctor'::public\.account_role/i);
  assert.match(migration, /d\.is_active\s*=\s*true/i);
});

test('prescription item reads inherit the same active patient/doctor ownership boundary', () => {
  const items = migration.split('create policy prescription_items_read_parties')[1] ?? '';
  assert.match(items, /join public\.profiles p/i);
  assert.match(items, /p\.user_id\s*=\s*\(select auth\.uid\(\)\)/i);
  assert.match(items, /p\.role\s*=\s*'patient'::public\.account_role/i);
  assert.match(items, /p\.is_active\s*=\s*true/i);
  assert.match(items, /join public\.profiles d/i);
  assert.match(items, /d\.user_id\s*=\s*\(select auth\.uid\(\)\)/i);
  assert.match(items, /d\.role\s*=\s*'doctor'::public\.account_role/i);
  assert.match(items, /d\.is_active\s*=\s*true/i);
});

// Regression guard: this file is also executed by the Mawaedak validation workflow.
