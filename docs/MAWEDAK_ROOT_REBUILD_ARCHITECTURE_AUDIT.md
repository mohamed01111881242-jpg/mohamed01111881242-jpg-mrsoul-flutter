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


## 11. Booking concurrency and uniqueness — verified

The production function `create_patient_appointment` checks for an existing active appointment at the same doctor/time, then inserts a pending appointment. Importantly, the database also has the partial unique index:

`appointments_active_doctor_slot_unique` on `(doctor_id, starts_at)` where status is pending or confirmed.

This index is the actual concurrent-booking backstop: two concurrent transactions cannot both retain an active booking for the same doctor and start time. The function catches `unique_violation` and returns a user-facing retry message. This is a verified positive control from the catalog and function body; a concurrent integration test is still required to prove application behavior under load.

Additional verified uniqueness constraints:
- `profiles_user_id_key`: one profile per auth user.
- `profiles_single_admin_idx`: at most one admin profile.
- `pharmacy_orders_one_active_per_prescription_idx`: at most one non-cancelled pharmacy order per prescription.
- `pharmacy_quotes_order_id_pharmacy_id_key`: one quote per pharmacy per order.
- `delivery_jobs_order_id_key`: at most one delivery job per pharmacy order.

## 12. Booking privacy and pharmacy routing observations

### Booking privacy
The inspected `create_patient_appointment` function rejects any patient address snapshot, address-sharing flag, location-sharing flag, or coordinates in the clinic-booking request. It writes null address/coordinates and false sharing flags into the appointment. This is a positive privacy control for this booking path.

### Pharmacy routing
The inspected `patient_request_pharmacy_delivery` overloads select one eligible pharmacy in the service area, ordered by creation time and ID, then create a pending quote for that pharmacy. The inspected `pharmacy_submit_quote` function forwards unavailable items to one next eligible pharmacy at a time, excluding pharmacies already attached to the order.

This implements sequential missing-item forwarding, not a simultaneous broadcast to every pharmacy in the area. Confirm that this is the intended operating model; if marketplace competition across multiple pharmacies is required, the domain workflow and quote fan-out need redesign rather than a UI-only change.

### Delivery completion
The inspected `courier_complete_delivery` function checks that the caller is an active platform courier assigned to an in-progress job, that all stops are picked up, cash collection is confirmed, proof-of-delivery exists in the private bucket and belongs to the caller, and (when GPS audit is enabled) at least two GPS samples exist. It computes GPS distance from stored samples, updates the delivery and pharmacy order, writes courier/platform ledger entries, and notifies the patient in one function transaction.

The function signature also accepts `p_gps_distance_km`, while the inspected body computes distance from GPS samples and does not use that argument. Remove or deprecate this unused parameter only through a versioned migration after checking all client call sites; do not alter the live signature directly.

## 13. Updated verification status

- **Verified from production catalog/function source:** doctor-slot unique index; profile-user unique index; one-admin partial unique index; one-active-order-per-prescription unique index; one-quote-per-pharmacy/order unique index; one-delivery-job-per-order unique index; booking RPC rejects patient address/location inputs.
- **Not yet verified by live role accounts:** concurrent booking behavior, doctor/patient isolation, pharmacy quote ownership, courier proof access, cash/ledger reconciliation and support-agent permission enforcement.
- **No writes were made to Production.**

## 14. Next discovery tasks

- Extract full constraints, indexes, triggers and enum definitions.
- Reconcile the 43/44 SECURITY DEFINER count discrepancy.
- Review complete definitions of every authenticated SECURITY DEFINER RPC.
- Trace repository pages and scripts to RPC call sites.
- Compare migration history with the live Production catalog.


## 15. Extended RPC authorization review

A fresh Production catalog/source pass confirmed that the inspected public SECURITY DEFINER RPCs have explicit ACLs: the returned set had no EXECUTE for `anon`; operational user RPCs grant EXECUTE to `authenticated`, while trigger/internal/admin-server routines are restricted to postgres/service_role. This corrects the common PostgreSQL default-PUBLIC concern for the inspected live ACL snapshot. Re-run after every migration because new functions inherit default privileges unless explicitly revoked.

The inspected admin RPCs `admin_get_available_couriers`, `admin_get_dispatchable_orders`, `admin_get_failed_delivery_jobs`, `admin_reassign_failed_delivery`, and `admin_record_courier_debt_payment` each check `private.is_active_admin()` before acting. `get_support_ticket_contact` checks active admin or active support agent plus the `view_patient_contact` permission and ticket assignment/access.

## 16. Confirmed workflow semantics and review items

### Doctor decline
`doctor_respond_to_appointment` locks the appointment row, checks ownership by the active doctor, and allows only pending → confirmed or pending → cancelled. A doctor decline is therefore stored as `cancelled`, not a distinct declined state. If reporting and patient-facing copy must distinguish patient cancellation from doctor decline, add an explicit reason/event or separate state in a planned state-machine migration.

### Patient approval of split quotes
`patient_approve_pharmacy_split` checks that the order belongs to the active patient, locks the order, validates quote ownership by order and submitted status, rejects duplicate quote IDs, prevents two selected pharmacies covering the same medicine item, and requires explicit partial-acceptance consent when not all prescription items are covered. It then marks selected quotes accepted and other pending/submitted quotes rejected, calculates the accepted subtotal and updates the order. It still needs adversarial tests for malformed quote-item coverage, concurrent approval attempts and monetary overflow/negative values across all quote write paths.

### Failed delivery reassignment
`admin_reassign_failed_delivery` is admin-only, locks a failed job, refuses reassignment if any pharmacy stop has already been picked up, and checks the new courier is an active platform courier in the delivery area. It resets billing distance, delivery fee and shares to zero and returns the order to preparing. This requires an explicit operational decision and regression test: a previously started job may have had a priced route snapshot; after reassignment the system must recompute a new map-billed route and shares before the courier can start/finish, and must not allow a zero-fee completion or inconsistent ledger entries. Verify the complete start-delivery RPC and all UI call sites before approval.

### Support privacy
The inspected contact RPC enforces a dedicated support permission and ticket access before revealing patient name/phone. This is a positive control, but the complete support read/write matrix (messages, internal notes, assignment, attachments, close/reopen, export) remains unverified.

## 17. Deployment readiness blockers — refreshed

The following remain release blockers, not cosmetic tasks:

1. Complete full function source + caller review for all state-changing RPCs and reconcile migration-vs-live definitions.
2. Prove the profile self-update boundary with a real isolated patient JWT and negative attempts to change role, active status, courier kind and area.
3. Run isolated role-based tests for patient, doctor, pharmacy, platform courier, pharmacy courier, support agent and admin, including cross-account IDOR attempts.
4. Prove full booking → doctor response → prescription → split pharmacy quotes → patient consent → preparation → dispatch → pickup → cash/proof/GPS completion.
5. Test concurrent booking, concurrent quote approval, idempotency, retry behavior and ledger reconciliation.
6. Resolve product decision: sequential pharmacy routing vs marketplace fan-out; model doctor decline/cancellation reasons; define failed-delivery repricing and rerouting.
7. Verify private Storage object access and attachment participant rules using actual role JWTs.
8. Configure and test production push worker secret/cron only after explicit authorization; test Android push on a physical device.
9. Verify Vercel Git integration/build source and access protection; current project has no confirmed GitHub-linked deployment for the latest audited commit.
10. Produce a signed Android release artifact and validate package ID, signing, versioning, install/upgrade, permissions and store assets. The current successful artifact is a debug APK only.
11. Complete backup/restore and rollback rehearsal; enable/configure password breach protection and resolve relevant security advisor warnings.
12. Obtain user approval for Production migrations, secrets/cron, production deployment and any public launch.

**Release verdict:** NOT READY for Production release or public launch. A debug build and successful isolated CI runs do not establish a production-ready service. No Production changes were made during this audit.


## 18. Vercel deployment state checked on 2027-01-01

The existing Vercel project `mawedak-pharma` currently reports a READY latest deployment:
- Deployment: `dpl_SpiS12p31suAZzrHY8tVDtzTD5gM`
- Commit: `e5460c8c3283f13fe63edca845d73acf1530353e`
- Branch: `feat/mawedak-patient-marketplace-v2`
- Deployment target: `null` (not identified as Production by the API response).
- URL: `https://mawedak-pharma-af50rmr64-mohamed2961994s-projects.vercel.app`

The team context reports Hobby plan and does not list this project among Git-linked projects, although the deployment metadata contains GitHub commit/branch information. Therefore do not assume automatic push-to-deploy is configured. Confirm project Git settings and the intended production branch before release.

The latest READY deployment is a preview candidate from the patient marketplace branch, not proof that the architecture-audit branch or latest code is deployed, and not proof of Production release. SSO protection is enabled for non-custom domains. No promotion or alias change was made.
