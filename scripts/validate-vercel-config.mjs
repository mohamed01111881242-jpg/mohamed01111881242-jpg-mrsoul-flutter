import assert from "node:assert/strict";
import { existsSync, readFileSync } from "node:fs";

const config = JSON.parse(readFileSync("vercel.json", "utf8"));
assert.deepEqual(config.rewrites, [
  { source: "/", destination: "/prototype/index.html" }
]);
assert.ok(existsSync("prototype/index.html"), "Mawaedak portal entry page must exist");
assert.ok(existsSync("prototype/patient/home.html"), "Patient marketplace page must exist");
assert.ok(existsSync("prototype/admin/index.html"), "Admin portal page must exist");
console.log("PASS: Vercel root route resolves to the Mawaedak portal and required role entry pages exist.");
