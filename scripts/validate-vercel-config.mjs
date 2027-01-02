import assert from "node:assert/strict";
import { existsSync, readFileSync } from "node:fs";

const config = JSON.parse(readFileSync("vercel.json", "utf8"));
assert.deepEqual(config.rewrites, [
  { source: "/", destination: "/prototype/patient/home.html" }
]);
assert.ok(existsSync("prototype/patient/home.html"), "Patient marketplace page must exist");
assert.ok(existsSync("prototype/patient/availability.html"), "Patient appointment discovery page must exist");
assert.ok(existsSync("prototype/patient/account.html"), "Patient account and sign-in page must exist");
console.log("PASS: Vercel root route opens the patient marketplace; booking and account entry pages exist.");
