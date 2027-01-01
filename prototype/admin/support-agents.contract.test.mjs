import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
const html=readFileSync(new URL("./support-agents.html",import.meta.url),"utf8");
const migration=readFileSync(new URL("../../supabase/migrations/20270101090000_admin_support_agent_controls.sql",import.meta.url),"utf8");
test("support staff console is active-admin only and creates staff through guarded edge function",()=>{
 assert.match(html,/p\.role!=="admin"\|\|!p\.is_active/);
 assert.match(html,/functions\.invoke\("admin-create-support-agent"/);
 assert.match(html,/الحساب موقوف/);
});
test("support staff permission changes use one server-side atomic RPC",()=>{
 assert.match(html,/rpc\("admin_set_support_agent_access",args\)/);
 assert.doesNotMatch(html,/from\("support_agents"\)\.update/);
 assert.match(migration,/private\.is_active_admin\(\)/);
 assert.match(migration,/update public\.profiles[\s\S]*update public\.support_agents/);
 assert.match(migration,/revoke all on function public\.admin_set_support_agent_access/);
});
test("sensitive permissions are explicit and all permission fields are represented",()=>{
 for(const p of ["can_view_all_tickets","can_assign_tickets","can_reply","can_close_tickets","can_view_patient_contact","can_add_internal_notes","can_manage_settings"]) assert.ok(html.includes(p));
 assert.match(migration,/p_can_view_patient_contact boolean default false/);
 assert.match(migration,/p_can_manage_settings boolean default false/);
});
