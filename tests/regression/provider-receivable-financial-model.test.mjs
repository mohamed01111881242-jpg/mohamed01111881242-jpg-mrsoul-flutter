import { readFileSync } from 'node:fs';
import test from 'node:test';
import assert from 'node:assert/strict';

const migration = readFileSync('supabase/migrations/20261227190000_partner_commission_receivable_accounts.sql','utf8');
const providerPortal = readFileSync('prototype/shared/partner-financial-account.html','utf8');
const adminPortal = readFileSync('prototype/admin/partner-settlement.html','utf8');
const courierPortal = readFileSync('prototype/courier/index.html','utf8');
const courierSettlement = readFileSync('prototype/admin/courier-settlement.html','utf8');
const pharmacyPortal = readFileSync('prototype/pharmacy/index.html','utf8');
const doctorPortal = readFileSync('prototype/doctor/appointments.html','utf8');

test('provider commissions are receivables from service providers, not customer checkout collections', () => {
  assert.match(migration,/partner_get_my_commission_account/);
  assert.match(migration,/admin_record_partner_commission_receipt/);
  assert.match(migration,/partner_commission_receipts/);
  assert.match(migration,/partner_profile_id\s*=\s*ph\.profile_id/i);
  assert.match(migration,/platform receivable from pharmacy; customer pays pharmacy directly/i);
  assert.match(providerPortal,/العميل يدفع لك مباشرةً/);
  assert.match(providerPortal,/عمولة المنصة المستحقة عليك فقط/);
  assert.match(providerPortal,/partner_get_my_commission_account/);
});

test('only an active admin can approve and record provider-to-platform commission settlements', () => {
  assert.match(migration,/private\.is_active_admin\(\)/);
  assert.match(migration,/admin_approve_partner_commission/);
  assert.match(migration,/v_row\.status<>'approved'/);
  assert.match(adminPortal,/مقدم الخدمة يحصل قيمة الخدمة من العميل مباشرة/);
  assert.match(adminPortal,/admin_approve_partner_commission/);
  assert.match(adminPortal,/admin_record_partner_commission_receipt/);
});

test('courier receives delivery cash from customer and owes only the platform share', () => {
  assert.match(courierPortal,/إجمالي رسوم التوصيل التي تحصلها نقدًا من العميل/);
  assert.match(courierSettlement,/حصة المندوب من رسوم التوصيل/);
  assert.match(courierSettlement,/حصة المنصة فقط تُسجل كمديونية على المندوب/);
  assert.doesNotMatch(courierSettlement,/تحصيل مديونية \(جنيه\)[\s\S]{0,200}مستحقات للمندوب/);
});

test('provider portals expose the commission account entry point', () => {
  assert.match(pharmacyPortal,/prototype\/shared\/partner-financial-account\.html/);
  assert.match(doctorPortal,/prototype\/shared\/partner-financial-account\.html/);
});
