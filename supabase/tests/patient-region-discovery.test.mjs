import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import test from "node:test";
import { Script } from "node:vm";

const html = readFileSync(new URL("../../prototype/patient/availability.html", import.meta.url), "utf8");
const accountHtml = readFileSync(new URL("../../prototype/patient/account.html", import.meta.url), "utf8");

test("patient discovery offers a region selector populated from real clinic results", () => {
  assert.match(html, /<select id="region">/);
  assert.match(html, /function populateRegions\(\)/);
  assert.ok(html.includes('(d.clinic_area||"").trim()===region'));
  assert.match(html, /areas\.includes\("العبور"\)/);
  assert.match(html, /لا توجد عيادات مسجلة حاليًا في العبور/);
});

test("region selector does not hardcode a fabricated list of locations", () => {
  const select = html.match(/<select id="region">([\s\S]*?)<\/select>/)?.[1] ?? "";
  assert.match(select, /كل المناطق المسجلة/);
  assert.doesNotMatch(select, /<option value="(?:العبور|القاهرة|مدينة نصر|المعادي)"/);
});


test("booking flow rejects past dates and expired slots", () => {
  assert.match(html, /\$\("day"\)\.min=localDateToday\(\)/);
  assert.match(html, /date<localDateToday\(\)/);
  assert.match(html, /new Date\(slot\.starts_at\)\.getTime\(\)<=Date\.now\(\)/);
});

test("booking submission prevents duplicate clicks and requires server confirmation", () => {
  assert.match(html, /const bookingInProgress=new Set\(\)/);
  assert.match(html, /if\(bookingInProgress\.has\(id\)\)return/);
  assert.match(html, /if\(!booking\?\.appointment_id\)throw Error/);
  assert.match(html, /finally\{bookingInProgress\.delete\(id\)/);
  assert.doesNotMatch(html, /rpc\("create_patient_appointment",bookingArgs\)/);
});

test("successful booking shows a persistent confirmation and medical-record link", () => {
  assert.ok(html.includes('$("bookingSuccess").innerHTML'));
  assert.match(html, /bookingSuccess\)\.innerHTML/);
  assert.match(html, /بانتظار تأكيد الطبيب/);
  assert.match(html, /prototype\/patient\/account\.html/);
  assert.match(html, /bookingInProgress\.has\(d\.doctor_clinic_id\)/);
});

test("patient appointment history shows a safe booking reference and consultation price", () => {
  assert.ok(accountHtml.includes('String(a.appointment_id).slice(0,8).toUpperCase()'));
  assert.ok(accountHtml.includes('Number(a.price_piasters||0)/100'));
  assert.ok(accountHtml.includes('get_patient_appointment_history'));
});
