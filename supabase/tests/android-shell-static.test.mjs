import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import test from "node:test";

const read = path => readFileSync(new URL(path, import.meta.url), "utf8");

test("Capacitor dependencies and four independent Android identities are pinned", () => {
  const pkg = JSON.parse(read("../../package.json"));
  const config = JSON.parse(read("../../capacitor.config.json"));
  const roles = JSON.parse(read("../../mobile/roles.json"));
  assert.equal(pkg.dependencies["@capacitor/core"], "9.0.0");
  assert.equal(pkg.dependencies["@capacitor/android"], "9.0.0");
  assert.equal(pkg.devDependencies["@capacitor/cli"], "9.0.0");
  assert.ok(config.appId.startsWith("com.mawaedak.pharma"));
  assert.equal(config.webDir, "www");
  assert.equal(config.android.allowMixedContent, false);
  assert.deepEqual(Object.keys(roles).sort(), ["courier", "doctor", "patient", "pharmacy"]);
  assert.equal(new Set(Object.values(roles).map(role => role.appId)).size, 4);
  assert.equal(JSON.parse(read("../../deno.json")).nodeModulesDir, "auto");
});

test("mobile sync script selects a role and bundles the prototype web shell", () => {
  const script = read("../../scripts/sync-mobile-web.mjs");
  assert.match(script, /cpSync\(source, destination, \{ recursive: true \}\)/);
  assert.match(script, /location\.replace\("\/\$\{config\.entry\}"\)/);
  assert.match(script, /process\.argv\[2\].*MAWEDAK_ROLE/);
  assert.doesNotMatch(script, /service_role|SUPABASE_SERVICE_ROLE_KEY/);
});

test("Android workflow builds and uploads four separate debug APKs without release secrets", () => {
  const workflow = read("../../.github/workflows/build-android-debug.yml");
  assert.match(workflow, /node-version: "24"/);
  assert.match(workflow, /android-actions\/setup-android@v4/);
  assert.match(workflow, /packages: "platform-tools"/);
  assert.match(workflow, /java-version: "21"/);
  assert.match(workflow, /matrix:[\s\S]*role: \[patient, doctor, pharmacy, courier\]/);
  assert.match(workflow, /npx cap add android/);
  assert.match(workflow, /assembleDebug/);
  assert.match(workflow, /Mawaedak-\$\{\{ matrix\.role \}\}\.apk/);
  assert.match(workflow, /actions\/upload-artifact@v4/);
  assert.doesNotMatch(workflow, /SIGNING_KEY|KEYSTORE_PASSWORD|service_role/i);
});
