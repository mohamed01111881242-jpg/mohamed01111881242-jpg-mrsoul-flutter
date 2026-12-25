import fs from "node:fs";
import assert from "node:assert/strict";

const root = process.cwd();
const read = (path) => fs.readFileSync(new URL(path, \`file://\${root}/\`), "utf8");
const migrations = [
  "supabase/migrations/20261225173509_restrict_delivery_settings_visibility.sql",
  "supabase/migrations/20261225173554_partner_role_applications.sql",
  "supabase/migrations/20261225173557_partner_admin_approval.sql",
  "supabase/migrations/20261225173600_partner_decision_audit.sql",
  "supabase/migrations/20261225173603_partner_facility_verification.sql",
  "supabase/migrations/20261225173606_lock_approved_partner_assignments.sql",
  "supabase/migrations/20261225173610_atomic_partner_provisioning.sql",
];
const sql = migrations.map(read);
const joined = sql.join("\n");
const fn = read("supabase/functions/admin-preflight-partner-application/index.ts");
const provisioner = read("supabase/functions/admin-provision-approved-partner/index.ts");
const adminUi = read("prototype/admin/applications.html");
const catalog = fs.readFileSync(new URL("supabase/tests/partner_onboarding_catalog_assertions.sql", \`file://\${root}/\`), "utf8");
const checks = [];

function check(name, condition, detail = "") {
  assert.ok(condition, \`FAIL: \${name}\${detail ? \` — \${detail}\` : ""}\`);
  checks.push(name);
}

for (const path of migrations) {
  check(\`migration exists on partner branch: \${path}\`, Boolean(read(path)));
}
check("migration order is chronological", migrations.every((p, i) => i === 0 || migrations[i - 1] < p));
check("role applications table has RLS", sql[1].toLowerCase().includes("create table if not exists public.role_applications") && /enable row level security/i.test(sql[1]));
check("applicant insert is identity-bound", sql[1].includes("auth.uid()") && /requested_role/i.test(sql[1]));
check("applicant cannot self-approve or assign courier", sql[1].includes("auth.uid()") && /courier_kind\s+is\s+null/i.test(sql[2]) && /assigned_pharmacy_id\s+is\s+null/i.test(sql[2]));
check("partner audit table is created", /create table if not exists public\.partner_provisioning_events/i.test(joined));
check("partner audit table has RLS", /partner_provisioning_events[\s\S]*?enable row level security/i.test(joined));
check("partner audit browser writes are revoked", /revoke all on public\.partner_provisioning_events from anon, authenticated/i.test(joined));
check("approval decision has audit trigger", /role_applications_audit_decision/i.test(joined));
check("approval requires active verified pharmacy for pharmacy couriers", /assigned_pharmacy_id/i.test(sql[2]) && /verified/i.test(sql[2]));
check("diagnostic center facility fields are constrained", /facility_type/i.test(sql[4]) && /facility_license_number/i.test(sql[4]));
check("provisioned transition is service-role only", /service_role/i.test(sql[5]) && /provisioned/i.test(sql[5]));
check("approved assignment is immutable", /assigned_pharmacy_id/i.test(sql[5]) && /courier_kind/i.test(sql[5]));
check("normalized pharmacy license unique index exists", /pharmacies_license_normalized_uidx/i.test(sql[4]) && /regexp_replace[(]btrim[(]license_number[)]/i.test(sql[4]));
check("preflight requires approved application", /status[^\n]{0,80}approved|approved[^\n]{0,80}status/i.test(fn));
check("preflight does not create Auth users", !/auth\.admin\.createUser|inviteUserByEmail|\.from\(["']profiles["']\)\.insert/i.test(fn));
check("preflight validates normalized pharmacy license", /normalizeLicense/i.test(fn) && /pharmacy_license_unique/i.test(fn));
check("catalog assertion checks normalized unique index", /pharmacies_license_normalized_uidx/i.test(catalog));
check("catalog assertion forbids browser audit writes", /browser write policy exists/i.test(catalog));

check("provisioning migration adds diagnostic license uniqueness", sql[6].includes("diagnostic_centers_license_normalized_uidx"));
check("provisioner locks approved application", sql[6].toLowerCase().includes("for update") && sql[6].includes("app.status <> 'approved'"));
check("provisioner blocks existing profile conversion", sql[6].includes("if exists(select 1 from public.profiles where user_id = app.user_id)"));
check("new pharmacy delivery starts disabled", /delivery_available[)]\s*values[\s\S]{0,220}app[.]phone,false[)]/i.test(sql[6]));
check("provisioner writes success audit and final state", sql[6].includes("partner_provisioning_events") && sql[6].includes("status='provisioned'"));
check("provisioner RPC is service-role only", sql[6].includes("grant execute on function public.provision_approved_partner(uuid,uuid,text) to service_role;"));
check("Edge Function validates active admin", provisioner.includes('role !== "admin"') && provisioner.includes("is_active !== true"));
check("Edge Function does not create or invite Auth identity", !provisioner.includes("inviteUserByEmail") && !provisioner.includes("auth.admin.createUser"));
check("admin UI requires confirmation and preflight before provisioning", adminUi.includes("window.confirm") && adminUi.includes("admin-preflight-partner-application") && adminUi.includes("admin-provision-approved-partner"));

console.log(\`PASS: \${checks.length} partner onboarding static checks\`);
for (const name of checks) console.log(\`✓ \${name}\`);
