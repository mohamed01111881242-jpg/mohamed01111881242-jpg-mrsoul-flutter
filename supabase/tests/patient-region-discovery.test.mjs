import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import test from "node:test";
import { Script } from "node:vm";

const html = readFileSync(new URL("../../prototype/patient/availability.html", import.meta.url), "utf8");

test("patient discovery offers a region selector populated from real clinic results", () => {
  assert.match(html, /<select id="region">/);
  assert.match(html, /function populateRegions\(\)/);
  assert.match(html, /doctors\.map\(d=>\(d\.clinic_area\|\|""\)\.trim\(\)\)/);
  assert.match(html, /areas\.includes\("العبور"\)/);
  assert.match(html, /d\.clinic_area===region/);
  assert.match(html, /لا توجد عيادات مسجلة حاليًا في العبور/);
});

test("region selector does not hardcode a fabricated list of locations", () => {
  const select = html.match(/<select id="region">([\s\S]*?)<\/select>/)?.[1] ?? "";
  assert.match(select, /كل المناطق المسجلة/);
  assert.doesNotMatch(select, /<option value="(?:العبور|القاهرة|مدينة نصر|المعادي)"/);
});

