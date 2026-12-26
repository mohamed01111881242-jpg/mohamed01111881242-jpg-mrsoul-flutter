import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import test from "node:test";
import { Script } from "node:vm";

const read = path => readFileSync(new URL(path, import.meta.url), "utf8");

test("PWA manifest is scoped to the Mawaedak prototype", () => {
  const manifest = JSON.parse(read("../../prototype/manifest.webmanifest"));
  assert.equal(manifest.start_url, "/prototype/index.html");
  assert.equal(manifest.scope, "/prototype/");
  assert.equal(manifest.display, "standalone");
  assert.equal(manifest.lang, "ar");
  assert.equal(manifest.dir, "rtl");
  assert.ok(manifest.icons.some(icon => icon.src === "/prototype/icon.svg" && icon.sizes === "any"));
});

test("all role entry points expose the installable app shell", () => {
  const pages = [
    "../../prototype/index.html",
    "../../prototype/patient/account.html",
    "../../prototype/patient/availability.html",
    "../../prototype/doctor/appointments.html",
    "../../prototype/pharmacy/index.html",
    "../../prototype/courier/index.html",
    "../../prototype/admin/index.html"
  ];
  for (const page of pages) {
    const html = read(page);
    assert.match(html, /rel="manifest" href="\/prototype\/manifest\.webmanifest"/, page);
    assert.match(html, /\/prototype\/pwa-register\.js/, page);
  }
});

test("service worker only falls back to a privacy-safe offline page", () => {
  const worker = read("../../prototype/sw.js");
  assert.match(worker, /request\.mode !== "navigate"/);
  assert.match(worker, /url\.origin !== self\.location\.origin/);
  assert.match(worker, /\/prototype\/offline\.html/);
  assert.doesNotMatch(worker, /supabase\.co|localStorage|sessionStorage|caches\.put\(request/);
  const offline = read("../../prototype/offline.html");
  assert.match(offline, /لا نحفظ بيانات المرضى أو الحجوزات أو الروشتات/);
});

test("PWA browser scripts parse without syntax errors", () => {
  assert.doesNotThrow(() => new Script(read("../../prototype/sw.js")));
  assert.doesNotThrow(() => new Script(read("../../prototype/pwa-register.js")));
});
