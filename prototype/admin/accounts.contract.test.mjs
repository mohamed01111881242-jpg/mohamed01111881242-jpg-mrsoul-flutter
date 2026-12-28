import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
const html=readFileSync(new URL("./accounts.html",import.meta.url),"utf8");
test("account page requires active admin session and excludes patient records",()=>{
 assert.match(html,/p\.role!=="admin"\|\|p\.is_active!==true/);
 assert.match(html,/\.neq\("role","patient"\)/);
 assert.doesNotMatch(html,/national_id_last4|patient_address|patient_location/);
});
test("account activation uses the audited admin RPC and never direct profile updates",()=>{
 assert.match(html,/rpc\("admin_set_profile_active",\{p_profile_id:id,p_is_active:next\}\)/);
 assert.match(html,/سيتم تسجيل العملية في سجل تدقيق الإدارة/);
 assert.doesNotMatch(html,/from\("profiles"\)\.update/);
});
test("admin account cannot be disabled from the account directory",()=>{
 assert.match(html,/r\.role==="admin"\?'<span class="muted">حساب الإدارة محمي/);
});
test("account listing is bounded and has a useful empty state",()=>{
 assert.match(html,/\.limit\(250\)/);
 assert.match(html,/يعكس بيانات قاعدة البيانات الحالية/);
});
