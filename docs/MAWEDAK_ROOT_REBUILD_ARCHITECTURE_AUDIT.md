# Mawedak Pharma — Root Rebuild Architecture Audit

**Status:** discovery baseline, not an implementation specification.  
**Environment inspected:** Supabase project `mawedak-pharma` (Production, read-only inspection).  
**Audit branch:** `architecture/mawedak-root-rebuild-audit`.  
**Safety:** no production schema, data, secrets, cron jobs, or deployments were changed.

## 1. Verified database baseline

A read-only catalog inspection reported:

- 52 public base tables and 554 public columns.
- 90 foreign-key relationships.
- 109 RLS policies.
- RLS enabled on all 52 public tables.
- 43 public `SECURITY DEFINER` functions in the latest count query.

The function count differs from an earlier audit snapshot (44). This is an unresolved audit discrepancy; reconcile by recording the exact catalog query, filters, and snapshot time before treating either count as canonical.

## 2. Verified authorization observations

### Function execution grants

The inspected SECURITY DEFINER function set showed no EXECUTE grant to `anon` for the returned functions. Several operational functions are executable by `authenticated`, including:

- Appointment creation: `create_patient_appointment_with_difficulty`
- Doctor actions: `doctor_respond_to_appointment`, `doctor_complete_appointment`, `doctor_issue_prescription`
- Patient pharmacy actions: `patient_request_pharmacy_delivery`, `patient_approve_pharmacy_split`
- Pharmacy quote actions: `pharmacy_submit_quote`, `pharmacy_mark_quote_ready`
- Courier actions: `courier_get_my_delivery_jobs`, `courier_pickup_delivery_stop`, `courier_complete_delivery`, `courier_record_gps_sample`, `courier_report_delivery_issue`
- Admin dispatch and finance functions are also executable by `authenticated`, but their inspected definitions reference the active-admin helper.

This list is a review inventory, not a security verdict. Each function still needs complete body review, caller-role matrix, ownership checks, input validation, state-transition checks, and negative tests.

### Helper functions

The inspected `private.is_active_admin()` helper checks that `auth.uid()` maps to an active profile with role `admin`. The inspected `private.current_profile_id()` resolves an active profile for `auth.uid()`.

### Table grants and RLS must be evaluated together

- `delivery_jobs`: authenticated has SELECT in the inspected column grants, but no UPDATE grant was present. A courier UPDATE policy therefore does not alone prove direct table updates are possible.
- `profiles`: authenticated has INSERT/SELECT/UPDATE column grants, while RLS policies constrain self-creation to an active `patient` profile and constrain administrative reads/updates. This combination deserves focused adversarial testing because column grants and row policies jointly determine the effective surface.
- `appointments`: the inspected authenticated column grants included SELECT only; patient creation is implemented through a SECURITY DEFINER RPC and an INSERT RLS policy exists. The effective application path must be traced before redesign.

## 3. Domain areas evidenced by the schema and policies

The live policy catalog confirms these domain areas exist:

1. Identity and role applications: profiles, role applications, support agents.
2. Clinical booking: appointments, clinics, doctors, specialties and availability.
3. Prescription workflow: prescriptions, prescription items and workflow attachments.
4. Pharmacy fulfilment: pharmacies, pharmacy orders, quotes and quote items.
5. Delivery operations: delivery jobs, stops, events, courier ledger, GPS samples and proof attachments.
6. Finance and administration: commission settings/ledger, courier debt payments, settings audit and operations audit.
7. Support: tickets, messages, events, agent permissions and audit.

This is a domain inventory, not yet a complete entity-relationship diagram. Foreign-key and state-enum extraction is still required.

## 4. High-priority architectural questions

### A. Identity and privilege boundaries
- Is there exactly one authoritative profile per auth user? The current profile helper returns one active profile with LIMIT 1 but does not itself establish uniqueness.
- Can self-service profile UPDATE change role, activation, or other privileged fields through granted columns? Inspect actual column-level UPDATE grants and all constraints/triggers.
- Are support-agent permissions consistently checked by every read, write, assignment and internal-note path?

### B. Appointment and clinical lifecycle
- Define one canonical appointment state machine, including patient cancellation, doctor accept/decline, absence, completion, prescription issuance and follow-up.
- Verify the appointment RPC enforces slot capacity, clinic/doctor relationship, active account status, price snapshot and patient-address sharing consent atomically.
- Confirm doctor-facing reads never expose patient address/GPS unless explicit consent is present.

### C. Pharmacy fulfilment and delivery
- Define invariants for split quotes, partial acceptance, unavailable items, pharmacy reassignment and order totals.
- Define a single delivery state machine for platform courier, pharmacy courier and no-delivery orders.
- Reconcile map billing distance versus GPS audit distance and make cash collection/provider receivables explicit.
- Verify reassignment, proof-of-delivery and ledger writes are atomic and idempotent.

### D. Attachments and sensitive data
- Trace each record_type in workflow_attachments to its parent row and participant authorization.
- Test private Storage object access independently of metadata-table RLS.
- Ensure signed URLs and file paths cannot be reused by unrelated roles.

## 5. Rebuild method

No broad rewrite should begin until the following artifacts are complete:

1. Full schema inventory: columns, types, nullability, defaults, PK/FK, unique/check constraints, indexes, enums and triggers.
2. Function inventory: full definitions, owner, SECURITY DEFINER status, search_path, EXECUTE grants and call sites.
3. Role-permission matrix: anonymous, patient, doctor, pharmacy, platform courier, pharmacy courier, support agent and admin.
4. State-machine definitions for appointments, prescriptions, pharmacy orders/quotes and delivery jobs.
5. UI-to-RPC trace for every user journey and every state-changing action.
6. Production-vs-migration drift report.
7. Isolated test environment with seeded synthetic accounts for every role.
8. Rollback-capable migrations and positive/negative RLS/RPC tests.

## 6. First vertical slice

Recommended first slice: **patient booking → doctor response → appointment completion**.

Acceptance criteria:
- A patient can only book for their own active profile.
- A doctor can only view/respond to appointments assigned to that doctor.
- A booking cannot overbook a slot under concurrent requests.
- Patient address/GPS is not visible to the doctor without explicit consent.
- Invalid state transitions fail atomically and leave no partial records.
- All authorization tests run against an isolated database, not Production.

Only after this slice passes should prescription and pharmacy fulfilment be built on the same domain rules.

## 7. Explicit non-actions

- No Production migrations or SQL mutations.
- No Production secret, Vault, cron, Edge Function or Storage changes.
- No patient/provider account creation or test data in Production.
- No PR merges, branch retargeting, or Production deployments.
- Existing UI-focused PRs remain unapproved pending architectural review.


## 9. Additional live catalog findings

### State enums (Production snapshot)

The current public enums are:

- `account_role`: patient, doctor, pharmacy, courier, admin, diagnostic_center, support_agent.
- `appointment_status`: pending, confirmed, cancelled, completed.
- `delivery_status`: unassigned, assigned, in_progress, delivered, failed, cancelled.
- `pharmacy_order_status`: awaiting_quotes, quoted, awaiting_patient_approval, approved, preparing, ready, picked_up, delivered, cancelled.
- `prescription_status`: draft, issued, cancelled.
- `ledger_entry_type`: delivery_share, platform_fee, debt_payment, adjustment.

These values expose lifecycle gaps to validate, not automatic defects. For example, appointment absence/no-show and doctor decline are not distinct appointment enum values in this snapshot; determine whether they are represented elsewhere (events, fields or related tables) before changing the state model.

### Trigger inventory

The live catalog contains triggers covering:

- Appointment notification enqueueing, follow-up notices and clinic commission recording.
- Delivery job preparation guards and courier-mode enforcement.
- Delivery-stop pharmacy-courier enforcement.
- Pharmacy-courier registration enforcement.
- Pharmacy commission recording.
- Single-admin identity enforcement, notification-preference creation and courier-area capacity enforcement on profiles.
- Role-application review guards and audit.
- Delivery/commission/notification/service-area settings audits.
- Support-agent audit, support-message timestamps/ticket touch, and support-ticket update guard/event logging.

These trigger side effects must be mapped into transaction boundaries. A rewrite that bypasses or duplicates them could create duplicate notifications, commissions or audit events.

### Architectural risk to investigate — profile mutation surface

The inspected authenticated column grants include UPDATE on profile columns such as `role`, `is_active`, `area` and `courier_kind`. RLS currently has an administrative UPDATE policy for profiles and a self-read policy, but the exact effective mutation boundary depends on all policies, column grants, constraints and the `enforce_single_admin_identity` / courier-capacity triggers.

This is a high-priority negative-test target: an authenticated patient must not be able to promote their role, activate another profile, or alter privileged courier attributes through direct PostgREST updates. No exploit is asserted from catalog inspection alone.

### State-model observations

The enum lists do not include a separate doctor-declined/no-show appointment state, a prescription fulfilled state, or an explicit pharmacy quote rejected/expired state. Before adding states, inspect related event/audit tables, RPC transition logic and application UI to determine whether those concepts are represented elsewhere or genuinely missing.

## 10. Next discovery tasks

- Extract full constraints, indexes, triggers and enum definitions.
- Reconcile the 43/44 SECURITY DEFINER count discrepancy.
- Review complete definitions of every authenticated SECURITY DEFINER RPC.
- Trace repository pages and scripts to RPC call sites.
- Compare migration history with the live Production catalog.
