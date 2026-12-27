import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const html = readFileSync(new URL("./operations.html", import.meta.url), "utf8");

test("admin access is restricted to an active admin profile", () => {
  assert.match(html, /from\("profiles"\)\.select\("id,full_name,role,is_active"\)/);
  assert.match(html, /p\.role!==\"admin\"\|\|p\.is_active!==true/);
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


import { runInNewContext } from "node:vm";

function makeElement() {
  const handlers = {};
  const classes = new Set();
  return {
    handlers, value: "", textContent: "", innerHTML: "",
    classList: {
      add: (...names) => names.forEach(n => classes.add(n)),
      remove: (...names) => names.forEach(n => classes.delete(n)),
      contains: name => classes.has(name)
    },
    addEventListener: (name, callback) => { handlers[name] = callback; }
  };
}

async function bootMockDashboard(profile) {
  const elements = new Map();
  const getElement = id => {
    if (!elements.has(id)) elements.set(id, makeElement());
    return elements.get(id);
  };
  const rpcCalls = [];
  let signOutCalls = 0;
  const client = {
    auth: {
      getSession: async () => ({ data: { session: null }, error: null }),
      onAuthStateChange: () => ({ data: { subscription: { unsubscribe() {} } } }),
      signInWithPassword: async () => ({ data: { user: { id: "synthetic-user" } }, error: null }),
      signOut: async () => { signOutCalls++; return { error: null }; }
    },
    from: table => ({
      select: columns => ({
        eq: (column, value) => ({
          maybeSingle: async () => {
            assert.equal(table, "profiles");
            assert.equal(columns, "id,full_name,role,is_active");
            assert.equal(column, "user_id");
            assert.equal(value, "synthetic-user");
            return { data: profile, error: null };
          }
        })
      })
    }),
    rpc: async (name, args) => {
      rpcCalls.push({ name, args });
      return { data: [], error: null };
    }
  };
  const context = {
    window: { supabase: { createClient: () => client } },
    document: { getElementById: getElement, querySelectorAll: () => [] },
    console, Date, Intl, Promise, confirm: () => true
  };
  const scriptStart = html.lastIndexOf("<script>");
  const scriptEnd = html.indexOf("</script>", scriptStart);
  const inline = scriptStart >= 0 && scriptEnd > scriptStart ? html.slice(scriptStart + 8, scriptEnd) : "";
  assert.ok(inline, "dashboard inline script must be present");
  runInNewContext(inline, context);
  await new Promise(resolve => setTimeout(resolve, 0));
  getElement("email").value = "synthetic-admin@example.test";
  getElement("password").value = "not-a-real-password";
  await getElement("loginForm").handlers.submit({ preventDefault() {} });
  return { elements, rpcCalls, signOutCalls };
}

test("mocked sign-in opens operations only for an active admin", async () => {
  const result = await bootMockDashboard({
    id: "synthetic-profile", full_name: "Synthetic Admin", role: "admin", is_active: true
  });
  assert.equal(result.elements.get("app").classList.contains("hidden"), false);
  assert.equal(result.elements.get("loginPanel").classList.contains("hidden"), true);
  assert.deepEqual(result.rpcCalls.map(call => call.name).sort(), [
    "admin_get_courier_financials",
    "admin_get_dispatchable_orders",
    "admin_get_failed_delivery_jobs"
  ]);
  assert.equal(result.signOutCalls, 0);
});

test("mocked sign-in rejects an inactive admin before any operational RPC", async () => {
  const result = await bootMockDashboard({
    id: "synthetic-profile", full_name: "Synthetic Admin", role: "admin", is_active: false
  });
  assert.equal(result.elements.get("app").classList.contains("hidden"), true);
  assert.equal(result.elements.get("loginPanel").classList.contains("hidden"), false);
  assert.equal(result.rpcCalls.length, 0);
  assert.equal(result.signOutCalls, 1);
});
