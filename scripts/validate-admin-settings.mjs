import { readFileSync } from "node:fs";

const path = "prototype/admin/settings.html";
const html = readFileSync(path, "utf8");
const match = html.match(/<script>([\s\S]*?)<\/script>/);
if (!match) throw new Error("Admin settings inline script was not found.");
new Function(match[1]);

const required = [
  'await verifyAdminSession()',
  'admin_settings_audit',
  'commission_settings_audit',
  'notification_settings_audit',
  'role!=="admin"',
  'is_active',
  'لا توجد أزرار حفظ أو تعديل',
];
for (const token of required) {
  if (!html.includes(token)) throw new Error("Missing admin settings safety contract: " + token);
}
if (/\.from\(["'](?:delivery|commission|notification)_settings["']\)\.update\(/.test(match[1])) {
  throw new Error("Settings page must remain read-only until write-path acceptance tests exist.");
}
console.log("PASS: admin settings JavaScript syntax, active-admin revalidation, audit sources, and read-only guard.");
