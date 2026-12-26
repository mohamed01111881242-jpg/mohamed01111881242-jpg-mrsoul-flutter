import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import test from "node:test";

const read = path => readFileSync(new URL(path, import.meta.url), "utf8");

test("admin settings portal is installable and linked as the real settings destination", () => {
  const settings = read("../../prototype/admin/settings.html");
  const home = read("../../prototype/index.html");
  const dashboard = read("../../prototype/admin/index.html");
  assert.match(settings, /rel="manifest" href="\/prototype\/manifest\.webmanifest"/);
  assert.match(settings, /\/prototype\/pwa-register\.js/);
  assert.match(home, /href="\/prototype\/admin\/settings\.html"/);
  assert.match(dashboard, /href="\/prototype\/admin\/settings\.html"/);
});

test("only an active admin can save delivery and notification settings", () => {
  const page = read("../../prototype/admin/settings.html");
  assert.match(page, /p\.role!=="admin"\|\|!p\.is_active/);
  assert.match(page, /await verifyAdminSession\(\)/);
  assert.match(page, /adminProfile\?\.user_id!==user\.id/);
  assert.match(page, /payload\.updated_by=tableKey===\"delivery\"\?user\.id:adminProfile\.id/);
  assert.match(page, /sb\.from\(tableKey\+"_settings"\)\.update\(payload\)/);
  assert.match(page, /deliverySaveBtn/);
  assert.match(page, /notificationSaveBtn/);
  assert.match(page, /saveSettings\("delivery"\)/);
  assert.match(page, /saveSettings\("notification"\)/);
  assert.doesNotMatch(page, /saveSettings\("commission"\)|commissionSaveBtn/);
  assert.doesNotMatch(page, /SUPABASE_SERVICE_ROLE_KEY/);
});

test("delivery and notification controls enforce database invariants and preserve audit history", () => {
  const page = read("../../prototype/admin/settings.html");
  assert.match(page, /payload\.billing_distance_source="map"/);
  assert.match(page, /payload\.courier_share_percent\+payload\.platform_share_percent!==100/);
  assert.match(page, /payload\.maximum_delivery_fee_piasters<payload\.minimum_delivery_fee_piasters/);
  assert.match(page, /parts\.length>6/);
  assert.match(page, /values\.some\(x=>!Number\.isInteger\(x\)\|\|x<1\|\|x>10080\)/);
  assert.match(page, /piasters>2147483647/);
  assert.match(page, /await loadAudit\(\)/);
  assert.match(page, /commission_settings/);
  assert.match(page, /الرسوم والعمولات للعرض فقط/);
});
