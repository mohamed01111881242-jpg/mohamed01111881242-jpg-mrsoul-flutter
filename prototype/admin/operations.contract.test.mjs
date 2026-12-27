import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const html = readFileSync(new URL("./operations.html", import.meta.url), "utf8");

test("admin access is restricted to an active admin profile", () => {
  assert.match(html, /from\("profiles"\)\.select\("id,full_name,role,is_active"\)/);
  assert.match(html, /p\.role!==\"admin\"\|\|p\.is_active!==true/);
  assert.match(html, /private\.is_active_admin/); // server-side authorization contract is documented in the UI source
});

test("dashboard calls the deployed RPC names with their exact argument keys", () => {
  assert.match(html, /rpc\("admin_get_dispatchable_orders"\)/);
  assert.match(html, /rpc\("admin_get_available_couriers",\{p_area:area\}\)/);
  assert.match(html, /p_order_id:o\.order_id,p_courier_profile_id:sel\.value,p_stop_pharmacy_ids:pharmacyIds/);
  assert.match(html, /p_delivery_job_id:j\.delivery_job_id,p_courier_profile_id:sel\.value/);
  assert.match(html, /rpc\("admin_get_courier_financials"\)/);
  assert.match(html, /p_courier_profile_id:r\.courier_profile_id,p_amount_piasters:amount,p_reference:null/);
});

test("rendered fields match the deployed RPC return contracts", () => {
  for (const field of [
    "order_id", "requested_at", "delivery_area", "delivery_address",
    "patient_name", "items_subtotal_piasters", "pharmacies",
    "pharmacy_id", "courier_profile_id", "current_debt_piasters",
    "debt_limit_piasters", "delivery_job_id", "failure_reason",
    "has_picked_stops", "current_platform_debt_piasters",
    "courier_share_due_piasters", "delivered_jobs", "last_debt_payment_at"
  ]) assert.ok(html.includes(field), `Missing RPC field: ${field}`);
});

test("picked-up pharmacy stops remain fail-closed for automatic reassignment", () => {
  assert.match(html, /if\(!j\.has_picked_stops\)loadCouriers/);
  assert.match(html, /j\.has_picked_stops\?'<div class="notice">تم استلام أصناف/);
  assert.match(html, /admin_reassign_failed_delivery/);
});

test("customer payments remain direct to providers and couriers", () => {
  assert.match(html, /المنصة لا تستلم أموال العميل/);
  assert.doesNotMatch(html, /createPaymentIntent|captureCustomerPayment|customer_payment_gateway/i);
});
