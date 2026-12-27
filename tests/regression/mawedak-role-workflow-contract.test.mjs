import { readFileSync } from 'node:fs';
import test from 'node:test';
import assert from 'node:assert/strict';

const read = path => readFileSync(path, 'utf8');
const patient = read('prototype/patient/availability.html');
const patientAccount = read('prototype/patient/account.html');
const adminDispatch = read('prototype/admin/dispatch.html');
const doctor = read('prototype/doctor/appointments.html');
const pharmacy = read('prototype/pharmacy/index.html');
const courier = read('prototype/courier/index.html');
const appointmentPrivacy = read('supabase/migrations/20261225021051_restore_patient_appointment_rpc.sql');
const prescriptionSql = read('supabase/migrations/20261225021046_doctor_issue_prescription_rpc.sql');
const pharmacySql = read('supabase/migrations/20261225021048_pharmacy_quote_workflow.sql');
const prepSql = read('supabase/migrations/20261225021055_pharmacy_preparation_workflow.sql');
const courierSql = read('supabase/migrations/20261225021050_courier_dispatch_and_cash_delivery.sql');

test('patient booking client and RPC preserve doctor-side address privacy by default', () => {
  assert.match(patient, /p_address_snapshot:\s*null/);
  assert.match(patient, /p_share_address:\s*false/);
  assert.match(patient, /p_share_location:\s*false/);
  assert.match(patient, /p_latitude:\s*null/);
  assert.match(patient, /p_longitude:\s*null/);
  assert.match(appointmentPrivacy, /p_share_address\s+boolean\s+default\s+false/i);
  assert.match(appointmentPrivacy, /p_share_location\s+boolean\s+default\s+false/i);
});

test('doctor prescription UI calls the server-owned prescription RPC with follow-up and item data', () => {
  assert.match(doctor, /sb\.rpc\(['"]doctor_issue_prescription['"]/);
  assert.match(doctor, /p_follow_up_at:\s*followAt/);
  assert.match(doctor, /p_follow_up_note:/);
  assert.match(doctor, /p_items:\s*items/);
  assert.match(prescriptionSql, /and a\.doctor_id\s*=\s*v_doctor_id/i);
  assert.match(prescriptionSql, /insert into public\.prescriptions/i);
  assert.match(prescriptionSql, /insert into public\.prescription_items/i);
  assert.match(prescriptionSql, /set status = 'completed'/i);
});

test('pharmacy UI and database implement quote, missing-item forwarding, patient split approval and preparation', () => {
  assert.match(pharmacy, /pharmacy_get_my_pending_quotes/);
  assert.match(pharmacy, /pharmacy_submit_quote/);
  assert.match(pharmacy, /pharmacy_get_my_accepted_orders/);
  assert.match(pharmacy, /pharmacy_mark_quote_ready/);
  assert.match(pharmacySql, /where qi\.quote_id=p_quote_id and not qi\.available/i);
  assert.match(pharmacySql, /insert into public\.pharmacy_quote_items/i);
  assert.match(pharmacySql, /create or replace function public\.patient_approve_pharmacy_split/i);
  assert.match(pharmacySql, /status='approved'::public\.pharmacy_order_status/i);
  assert.match(prepSql, /q\.prepared_at is null/i);
  assert.match(prepSql, /create or replace function public\.admin_get_dispatchable_orders/i);
});

test('patient prescription delivery UI requests pharmacy quotes and lets the patient approve the split', () => {
  assert.match(patientAccount, /patient_request_pharmacy_delivery/);
  assert.match(patientAccount, /patient_approve_pharmacy_split/);
  assert.match(patientAccount, /p_delivery_latitude:/);
  assert.match(patientAccount, /p_delivery_longitude:/);
  assert.match(patientAccount, /data-partial/);
  assert.match(patientAccount, /اختر الصيدليات التي توافق على عروضها/);
  assert.match(pharmacySql, /create or replace function public\.patient_approve_pharmacy_split/i);
});

test('admin dispatch waits for patient approval and all accepted pharmacies to prepare', () => {
  assert.match(adminDispatch, /admin_get_dispatchable_orders/);
  assert.match(adminDispatch, /admin_dispatch_pharmacy_order/);
  assert.match(prepSql, /q\.prepared_at is null/i);
  assert.match(courierSql, /o\.patient_approved_at is not null/i);
});

test('courier UI calls server route calculation, ordered pickup, GPS audit and cash-proof completion', () => {
  assert.match(courier, /functions\.invoke\(['"]courier-start-delivery['"]/);
  assert.match(courier, /courier_pickup_delivery_stop/);
  assert.match(courier, /courier_record_gps_sample/);
  assert.match(courier, /courier_complete_delivery/);
  assert.match(courier, /p_cash_collected:\s*true/);
  assert.match(courier, /p_proof_of_delivery_path:\s*path/);
  assert.match(courierSql, /create or replace function public\.admin_dispatch_pharmacy_order/i);
  assert.match(courierSql, /create or replace function public\.courier_pickup_delivery_stop/i);
  assert.match(courierSql, /create or replace function public\.courier_complete_delivery/i);
  assert.match(courierSql, /billing_distance_km=p_map_distance_km/i);
  assert.match(courierSql, /'billing_distance_source','map'/i);
  assert.match(courierSql, /gps_distance_km=case when v_gps_enabled then 0 else null end/i);
});

test('courier client does not submit a client-calculated distance as the billing source', () => {
  const start = courier.indexOf('async function startJob(button)');
  const end = courier.indexOf('\nasync function pickup(', start);
  assert.notEqual(start, -1);
  assert.notEqual(end, -1);
  const body = courier.slice(start, end);
  assert.match(body, /courier-start-delivery/);
  assert.doesNotMatch(body, /billing_distance_km\s*:/);
});
