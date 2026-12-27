import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const patient = readFileSync("prototype/patient/account.html", "utf8");
const media = readFileSync("prototype/shared/media-notifications.js", "utf8");
const courier = readFileSync("prototype/courier/index.html", "utf8");

test("private medical attachments use short-lived signed URLs", () => {
  assert.match(media, /createSignedUrl\(item\.file_path,\s*60\)/);
  assert.match(patient, /createSignedUrl\(job\.proof_of_delivery_path,\s*60\)/);
  assert.doesNotMatch(patient + media, /getPublicUrl\s*\(/);
});

test("courier proof uploads remain scoped to the private bucket", () => {
  assert.match(courier, /storage\.from\(["']mawedak-private-files["']\)\.upload/);
  assert.match(courier, /delivery-proof\//);
});
