import { readFileSync } from 'node:fs';
import test from 'node:test';
import assert from 'node:assert/strict';

const read = path => readFileSync(path, 'utf8');
const partnerBase = read('supabase/migrations/20261224124348_fixed_partner_commissions_and_review_only_ledger.sql');
const partnerAutomation = read('supabase/migrations/20261224124444_commission_automation_audit_and_reporting.sql');
const partnerReceivables = read('supabase/migrations/20261227190000_partner_commission_receivable_accounts.sql');
const courierDispatch = read('supabase/migrations/20261225021050_courier_dispatch_and_cash_delivery.sql');
const courierSerialization = read('supabase/migrations/20261226130000_courier_ledger_serialization.sql');
const partnerAccountUi = read('prototype/shared/partner-financial-account.html');
const partnerAdminUi = read('prototype/admin/partner-settlement.html');
const courierAdminUi = read('prototype/admin/courier-settlement.html');
const patientAccountUi = read('prototype/patient/account.html');
const patientBookingUi = read('prototype/patient/availability.html');

test('platform does not enable customer collection and partner fees are receivables only', () => {
  assert.match(partnerBase, /collection_enabled boolean not null default false check \(collection_enabled = false\)/i);
  assert.match(partnerBase, /fixed_fee_piasters integer not null/i);
  assert.match(partnerReceivables, /Provider commission receivables: customers pay providers directly/i);
  assert.match(partnerReceivables, /partner_commission_receipts/i);
  assert.match(partnerReceivables, /admin_record_partner_commission_receipt/i);
  assert.match(partnerReceivables, /set status='settled',settled_at=now\(\)/i);
});

test('completed clinic and delivered pharmacy work create platform commission receivables against the provider', () => {
  assert.match(partnerAutomation, /create or replace function public\.record_clinic_commission/i);
  assert.match(partnerAutomation, /insert into public\.commission_ledger/i);
  assert.match(partnerAutomation, /new\.status = 'completed'/i);
  assert.match(partnerReceivables, /partner_profile_id = ph\.profile_id/i);
  assert.match(partnerReceivables, /partner_profile_id = c\.owner_profile_id/i);
  assert.match(partnerReceivables, /customer pays pharmacy directly/i);
});

test('courier collects delivery cash from customer and owes only platform share to platform', () => {
  assert.match(courierDispatch, /cash_collection_enabled/i);
  assert.match(courierSerialization, /if not coalesce\(p_cash_collected,false\) then/i);
  assert.match(courierSerialization, /'delivery_share'::public\.ledger_entry_type/i);
  assert.match(courierSerialization, /'platform_fee'::public\.ledger_entry_type/i);
  assert.match(courierSerialization, /'مستحق المنصة من التحصيل النقدي'/i);
  assert.match(courierAdminUi, /المندوب يحصل رسوم التوصيل من العميل مباشرة/i);
  assert.match(courierAdminUi, /حصة المندوب هي الجزء الذي يحتفظ به من النقد المحصل/i);
});

test('provider and admin financial screens describe direct customer payment and separate platform settlement', () => {
  assert.match(partnerAccountUi, /العميل يدفع لك مباشرةً/i);
  assert.match(partnerAccountUi, /لا تخصم المنصة قيمة الكشف أو الدواء من العميل/i);
  assert.match(partnerAdminUi, /مقدم الخدمة يحصل قيمة الخدمة من العميل مباشرة/i);
  assert.match(partnerAdminUi, /تسجيل استلام العمولة/i);
  assert.match(patientAccountUi, /تدفع قيمة كل صنف للصيدلية التي توفره مباشرةً/i);
  assert.match(patientAccountUi, /رسوم التوصيل للمندوب نقدًا عند الاستلام/i);
  assert.match(patientBookingUi, /تدفع قيمة الكشف للطبيب أو العيادة مباشرةً/i);
});

test('no partner receivable is recorded as customer money collected by the platform', () => {
  assert.match(partnerReceivables, /platform records only its[\s\S]*?commission receivable/i);
  assert.doesNotMatch(partnerReceivables, /payment_gateway|customer_payment_intent|capture_customer_payment/i);
});
