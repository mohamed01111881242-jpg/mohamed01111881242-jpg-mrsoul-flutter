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
  'p.user_id!==data.user.id',
  'adminProfile?.user_id!==user.id',
  'role!=="admin"',
  'is_active',
  'deliverySaveBtn',
  'notificationSaveBtn',
  'saveSettings("delivery")',
  'saveSettings("notification")',
  'payload.billing_distance_source="map"',
  'payload.courier_share_percent+payload.platform_share_percent!==100',
  'await loadAudit()',
  'payload.updated_by=tableKey==="delivery"?user.id:adminProfile.id',
];
for (const token of required) {
  if (!html.includes(token)) throw new Error("Missing admin settings safety contract: " + token);
}

const script = match[1];
if (/\.from\(["'](?:admin_settings_audit|commission_settings_audit|notification_settings_audit)["']\)\.(?:insert|update|delete|upsert)\(/.test(script)) {
  throw new Error("Settings UI must never write directly to append-only audit tables.");
}
if (/saveSettings\(["']commission["']\)|commissionSaveBtn|\.from\(["']commission_settings["']\)\.update\(/.test(script)) {
  throw new Error("Commission collection remains locked during the pilot.");
}
if (!/\.from\(tableKey\+"_settings"\)\.update\(payload\)/.test(script)) {
  throw new Error("Expected controlled settings update path is missing.");
}
if (/SUPABASE_SERVICE_ROLE_KEY/.test(script)) {
  throw new Error("A service-role key must never appear in browser settings code.");
}
console.log("PASS: admin settings syntax, active-admin revalidation, scoped editable settings, fixed map billing, and append-only audit path.");
