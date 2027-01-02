import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const portal = readFileSync(new URL("../../prototype/pharmacy-courier/index.html", import.meta.url), "utf8");
const index = readFileSync(new URL("../../prototype/index.html", import.meta.url), "utf8");

test("role portal links render as separate anchors without escaped newline text", () => {
  assert.ok(index.includes('href="/prototype/pharmacy-courier/index.html"'));
  assert.ok(!index.includes("\\n<a class=\"card\""), "portal anchor must not be preceded by a literal escaped newline");
});

test("pharmacy courier portal uses scoped server RPCs and never reads patient delivery data", () => {
  assert.match(portal, /rpc\("pharmacy_courier_get_my_stops"\)/);
  assert.match(portal, /rpc\("pharmacy_courier_confirm_handoff"/);
  assert.doesNotMatch(portal, /from\(["']delivery_stops["']\)/);
  assert.doesNotMatch(portal, /patient_(?:address|phone|latitude|longitude)|address_snapshot|patient_latitude|patient_longitude/i);
});
