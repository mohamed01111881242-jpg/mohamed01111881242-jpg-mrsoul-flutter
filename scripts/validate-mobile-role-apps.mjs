import assert from "node:assert/strict";
import { existsSync, readFileSync } from "node:fs";
import { resolve } from "node:path";

const root = process.cwd();
const roles = JSON.parse(readFileSync(resolve(root, "mobile/roles.json"), "utf8"));
const expected = ["patient", "doctor", "pharmacy", "courier"];
assert.deepEqual(Object.keys(roles).sort(), expected.sort(), "Exactly four separate role apps must be configured.");
const appIds = Object.values(roles).map(role => role.appId);
assert.equal(new Set(appIds).size, 4, "Each role app must have a unique Android application ID.");
for (const [role, config] of Object.entries(roles)) {
    assert.ok(config.appId.startsWith("com.mawaedak.pharma."), `${role} app ID must use the Mawaedak namespace.`);
  assert.ok(config.appName.includes("موعدك فارما"), `${role} app name must be branded.`);
  assert.ok(existsSync(resolve(root, config.entry)), `${role} launch page does not exist: ${config.entry}`);
}
const patientAvailability = readFileSync(resolve(root, "prototype/patient/availability.html"), "utf8");
assert.ok(patientAvailability.includes("create_patient_appointment_with_difficulty"), "Patient booking must call the difficulty-aware RPC.");
assert.ok(!patientAvailability.includes('sb.rpc("create_patient_appointment",bookingArgs)'), "Patient booking must not silently fall back to a legacy RPC that drops case difficulty.");
const workflow = readFileSync(resolve(root, ".github/workflows/build-android-debug.yml"), "utf8");
for (const role of expected) assert.ok(workflow.includes(role), `Android workflow is missing ${role}.`);
console.log("Validated four distinct Mawaedak Android app IDs, names, launch pages, and build matrix.");
