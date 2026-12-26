import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import test from "node:test";
import { Script } from "node:vm";

const read = path => readFileSync(new URL(path, import.meta.url), "utf8");

test("Capacitor package and app identity are pinned", () => {
  const pkg = JSON.parse(read("../../package.json"));
  const config = JSON.parse(read("../../capacitor.config.json"));
  assert.equal(pkg.dependencies["@capacitor/core"], "9.0.0");
  assert.equal(pkg.dependencies["@capacitor/android"], "9.0.0");
  assert.equal(pkg.devDependencies["@capacitor/cli"], "9.0.0");
  assert.equal(config.appId, "com.mawaedak.pharma");
  assert.equal(config.webDir, "www");
  assert.equal(config.android.allowMixedContent, false);
  assert.equal(JSON.parse(read("../../deno.json")).nodeModulesDir, "auto");
});

test("mobile sync script is valid and bundles only the prototype web shell", () => {
  const script = read("../../scripts/sync-mobile-web.mjs");
  assert.doesNotThrow(() => new Script(script));
  assert.match(script, /cpSync\(source, destination, \{ recursive: true \}\)/);
  assert.match(script, /location\.replace\("\/prototype\/index\.html"\)/);
  assert.doesNotMatch(script, /service_role|SUPABASE_SERVICE_ROLE_KEY/);
});

test("Android workflow builds and uploads a debug APK without release secrets", () => {
  const workflow = read("../../.github/workflows/build-android-debug.yml");
  assert.match(workflow, /node-version: "24"/);
  assert.match(workflow, /android-actions\/setup-android@v4/);
  assert.match(workflow, /packages: "platform-tools"/);
  assert.match(workflow, /java-version: "21"/);
  assert.match(workflow, /npx cap add android/);
  assert.match(workflow, /assembleDebug/);
  assert.match(workflow, /app-debug\.apk/);
  assert.match(workflow, /actions\/upload-artifact@v4/);
  assert.doesNotMatch(workflow, /SIGNING_KEY|KEYSTORE_PASSWORD|service_role/i);
});
