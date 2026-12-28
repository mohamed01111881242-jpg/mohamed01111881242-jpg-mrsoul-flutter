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
    handlers, value: "", textContent: "", innerHTML: "", checkValidity: () => true,
    classList: {
      add: (...names) => names.forEach(n => classes.add(n)),
      remove: (...names) => names.forEach(n => classes.delete(n)),
      contains: name => classes.has(name)
    },
    addEventListener: (name, callback) => { handlers[name] = callback; }
  };
}

async function bootMockDashboard(profile, rpcData = {}) {
  const elements = new Map();
  const getElement = id => {
    if (!elements.has(id)) elements.set(id, makeElement());
    return elements.get(id);
  };
  const rpcCalls = [];
  const buttons = new Map();
  const buttonFor = selector => {
    if (!buttons.has(selector)) {
      const match = selector.match(/data-(dispatch|reassign|pay)/);
      const kind = match?.[1];
      const button = makeElement();
      button.dataset = kind ? { [kind]: "0" } : {};
      button.disabled = false;
      buttons.set(selector, button);
    }
    return buttons.get(selector);
  };
  let signOutCalls = 0;
  const recoveryCalls = [];
  const client = {
    auth: {
      getSession: async () => ({ data: { session: null }, error: null }),
      onAuthStateChange: () => ({ data: { subscription: { unsubscribe() {} } } }),
      signInWithPassword: async () => ({ data: { user: { id: "synthetic-user" } }, error: null }),
      resetPasswordForEmail: async (email, options) => { recoveryCalls.push({ email, options }); return { data: {}, error: null }; },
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
      return { data: rpcData[name] ?? [], error: null };
    }
  };
  const context = {
    window: { location: { origin: "https://preview.example.test" }, supabase: { createClient: () => client } },
    document: {
      getElementById: getElement,
      querySelectorAll: () => [],
      querySelector: selector => {
        const kind = selector.includes("data-dispatch") ? "dispatch"
          : selector.includes("data-reassign") ? "reassign"
          : selector.includes("data-pay") ? "pay" : null;
        return kind ? buttonFor(`[data-${kind}]`) : null;
      }
    },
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
  return { elements, rpcCalls, signOutCalls, recoveryCalls, buttons, context };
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


test("dispatch sends the selected courier and every approved pharmacy stop", async () => {
  const order = {
    order_id: "order-synthetic-1", delivery_area: "العبور", requested_at: "2026-12-28T10:00:00Z",
    patient_name: "Synthetic Patient", items_subtotal_piasters: 12500,
    delivery_address: "Synthetic address", pharmacies: [
      { pharmacy_id: "pharmacy-a", name: "Pharmacy A", address: "Area A" },
      { pharmacy_id: "pharmacy-b", name: "Pharmacy B", address: "Area B" }
    ]
  };
  const result = await bootMockDashboard(
    { id: "synthetic-profile", full_name: "Synthetic Admin", role: "admin", is_active: true },
    { admin_get_dispatchable_orders: [order],
      admin_get_available_couriers: [{ courier_profile_id: "courier-7", full_name: "Synthetic Courier", current_debt_piasters: 0, debt_limit_piasters: 50000 }] }
  );
  result.elements.get("courier-0").value = "courier-7";
  await result.context.dispatchOrder(0);
  const dispatch = result.rpcCalls.find(call => call.name === "admin_dispatch_pharmacy_order");
  assert.deepEqual(JSON.parse(JSON.stringify(dispatch.args)), {
    p_order_id: "order-synthetic-1",
    p_courier_profile_id: "courier-7",
    p_stop_pharmacy_ids: ["pharmacy-a", "pharmacy-b"]
  });
});

test("failed task with picked pharmacy stops does not render reassignment action", async () => {
  const result = await bootMockDashboard(
    { id: "synthetic-profile", full_name: "Synthetic Admin", role: "admin", is_active: true },
    { admin_get_failed_delivery_jobs: [{
      delivery_job_id: "job-synthetic-1", delivery_area: "العبور",
      order_id: "order-synthetic-1", failure_reason: "Synthetic failure", has_picked_stops: true
    }] }
  );
  assert.equal(result.elements.get("failed").innerHTML.includes("data-reassign"), false);
  assert.equal(result.elements.get("failed").innerHTML.includes("إعادة الإسناد الآلية ممنوعة"), true);
  assert.equal(result.rpcCalls.some(call => call.name === "admin_reassign_failed_delivery"), false);
});

test("courier debt payment rejects amounts above debt and submits valid amount in piasters", async () => {
  const result = await bootMockDashboard(
    { id: "synthetic-profile", full_name: "Synthetic Admin", role: "admin", is_active: true },
    { admin_get_courier_financials: [{
      courier_profile_id: "courier-7", full_name: "Synthetic Courier", area: "العبور",
      current_platform_debt_piasters: 25000, courier_share_due_piasters: 0,
      delivered_jobs: 2, last_debt_payment_at: null
    }] }
  );
  const input = result.context.document.getElementById("pay-0");
  input.value = "300";
  await result.context.recordPayment(0);
  assert.equal(result.rpcCalls.some(call => call.name === "admin_record_courier_debt_payment"), false);
  input.value = "125.50";
  await result.context.recordPayment(0);
  const payment = result.rpcCalls.find(call => call.name === "admin_record_courier_debt_payment");
  assert.deepEqual(JSON.parse(JSON.stringify(payment.args)), {
    p_courier_profile_id: "courier-7", p_amount_piasters: 12550, p_reference: null
  });
});


test("forgot-password requests recovery only after explicit click and uses the recovery page redirect", async () => {
  const result = await bootMockDashboard({
    id: "synthetic-profile", full_name: "Synthetic Admin", role: "admin", is_active: true
  });
  assert.equal(result.recoveryCalls.length, 0, "no recovery email is requested automatically");
  result.elements.get("email").value = "synthetic-admin@example.test";
  await result.elements.get("forgotPasswordBtn").handlers.click();
  assert.equal(result.recoveryCalls.length, 1);
  assert.deepEqual(JSON.parse(JSON.stringify(result.recoveryCalls[0])), {
    email: "synthetic-admin@example.test",
    options: { redirectTo: "https://preview.example.test/auth/recovery.html" }
  });
  assert.match(result.elements.get("recoveryStatus").textContent, /إذا كان البريد مرتبطًا بحساب/);
});


test("operations dashboard shows truthful live summary metrics without fabricated activity", () => {
  for (const id of ["metricOrders", "metricFailed", "metricCouriers", "metricDebt", "metricDue", "metricDelivered", "metricWorkload", "metricHealth", "lastUpdated"]) {
    assert.ok(html.includes('id="' + id + '"'), "Missing live dashboard metric: " + id);
  }
  assert.match(html, /function renderOverview\(\)/);
  assert.match(html, /financeRows\.reduce/);
  assert.match(html, /لا يعني ذلك بالضرورة عدم وجود حجوزات أو روشتات/);
  assert.match(html, /هذه ليست قيمة مالية صفرية مؤكدة لكل المنظومة/);
  assert.match(html, /آخر تحديث:/);
});

test("dashboard explains operational scope and distinguishes source errors from empty results", () => {
  assert.match(html, /طلبات وافق أصحابها على التوزيع وأصبحت جاهزة لتكليف مندوب/);
  assert.match(html, /الأرصدة هنا تخص حسابات المندوبين ومستحقات المنصة منهم/);
  assert.match(html, /يوجد مصدر لم يكتمل تحميله/);
  assert.match(html, /تم تحميل مصادر التشغيل الثلاثة/);
});
