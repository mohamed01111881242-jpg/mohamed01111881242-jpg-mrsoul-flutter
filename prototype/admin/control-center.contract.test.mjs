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
test("clinic creation form calls the audited RPC and creates no direct browser insert",()=>{
 assert.match(clinics,/<form id="createClinic"/);
 assert.match(clinics,/rpc\("admin_create_clinic"/);
 assert.doesNotMatch(clinics,/from\("clinics"\)\.insert/);
});
test("clinic creation migration keeps new clinics inactive and records audit",()=>{
 const migration=readFileSync(new URL("../../supabase/migrations/20261228110000_admin_create_clinic_with_audit.sql",import.meta.url),"utf8");
 assert.match(migration,/security definer/);
 assert.match(migration,/where user_id = auth\.uid\(\)[\s\S]*role = 'admin'[\s\S]*is_active = true/);
 assert.match(migration,/clinic_created/);
 assert.match(migration,/is_active/);
 assert.match(migration,/grant execute[\s\S]*authenticated/);
});
