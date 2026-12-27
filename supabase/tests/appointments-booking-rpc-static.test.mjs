import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const bookingPage = readFileSync("prototype/patient/availability.html", "utf8");

test("patient booking uses the difficulty-aware RPC without an insecure fallback", () => {
  assert.match(bookingPage, /rpc\(["']create_patient_appointment_with_difficulty["']/);
  assert.doesNotMatch(bookingPage, /rpc\(["']create_patient_appointment["']/);
});
