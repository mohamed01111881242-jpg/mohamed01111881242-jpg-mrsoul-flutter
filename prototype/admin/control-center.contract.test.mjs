import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
const control=readFileSync(new URL("./control-center.html",import.meta.url),"utf8");
const clinics=readFileSync(new URL("./clinics.html",import.meta.url),"utf8");
test("control center authenticates active admin and loads real database counts",()=>{
 assert.match(control,/p\.role!=="admin"\|\|!p\.is_active/);
 assert.match(control,/count\("appointments"\)/);
 assert.match(control,/count\("pharmacies"\)/);
 assert.doesNotMatch(control,/١٬٢٤٦|مريض تجريبي/);
});
test("control center links implemented modules and labels unavailable modules honestly",()=>{
 for(const p of ["accounts.html","clinics.html","operations.html"]) assert.ok(control.includes(p));
 assert.match(control,/قيد التنفيذ — غير متاح بعد/);
});
test("clinic directory is admin-only and activation uses audited RPC",()=>{
 assert.match(clinics,/p\.role!=="admin"\|\|!p\.is_active/);
 assert.match(clinics,/rpc\("admin_set_clinic_active",\{p_clinic_id:id,p_is_active:next\}\)/);
 assert.doesNotMatch(clinics,/from\("clinics"\)\.update/);
});
test("clinic creation is not exposed until an audited create operation exists",()=>{
 assert.match(clinics,/إضافة عيادة جديدة غير متاحة بعد/);
 assert.doesNotMatch(clinics,/<form[^>]*id="createClinic"/);
});
