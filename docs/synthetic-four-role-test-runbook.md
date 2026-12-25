# Synthetic Four-Role End-to-End Test Runbook

Status: **prepared, not yet executed**  
Scope: isolated synthetic test environment only. This runbook is not evidence of production readiness.

## 1. Non-negotiable safety boundary

- Never create test identities, test appointments, prescriptions, addresses, GPS points, delivery jobs, or payment records in the production Supabase project.
- Never use real names, phone numbers, email addresses, national IDs, prescriptions, medicine orders, or patient coordinates. Use reserved `.test` emails and obviously fictional labels.
- Do not use the public demo as a backend test. It is a browser-only simulation and does not prove database/API behavior.
- Do not use a Supabase paid development branch under the zero-cost constraint. Use a disposable local Supabase stack or a disposable PostgreSQL test service in GitHub Actions.
- If the isolated environment cannot provide Auth, Storage, Edge Functions, and the complete schema, mark the relevant test **BLOCKED**. Do not substitute production.
- Use a mock/private test routing adapter with fixed synthetic coordinates. Do not call a public routing demo or send patient coordinates to a third party.
- Keep real cash collection, SMS/email delivery, push notifications, and medicine fulfillment disabled. Assert simulated events only.
- The production database, Vercel Production deployment, SSO settings, secrets, and production migrations are out of scope.

## 2. Synthetic actor roster

Use these stable labels only inside the isolated environment. Generate fresh UUIDs per run; do not reuse production IDs.

| Actor | Test identity | Allowed test scope |
|---|---|---|
| Patient P-01 | `patient-01@example.test` | Own booking, own prescription, own split approval, own delivery status |
| Doctor D-01 | `doctor-01@example.test` | Assigned clinic, assigned appointments, prescription and follow-up |
| Pharmacy PH-01 | `pharmacy-01@example.test` | Only its allocated quote items and preparation status |
| Pharmacy PH-02 | `pharmacy-02@example.test` | Only items forwarded to it and its own preparation status |
| Courier C-01 | `courier-01@example.test` | Only assigned delivery, ordered stops, synthetic route, cash simulation |
| Admin A-01 | `admin-01@example.test` | Test-only provisioning, dispatch, settings, audit |
| Support S-01 | `support-01@example.test` | Only explicitly assigned support ticket and permitted fields |

All actors must be separate Auth identities and separate profiles. The test must fail if a role is inferred from client input or an applicant can grant themselves a role. Partner provisioning must be performed through the same admin/server-side path used by the product, but only in the isolated environment.

## 3. Environment entry criteria

Before running any scenario, record:

- Git commit SHA and workflow run URL.
- Database engine/version and exact migration set applied.
- Whether Auth, Storage, Edge Functions, and the routing mock are available.
- Test run ID, start/end timestamps, and test operator.
- Browser/device and build URL for UI checks.
- A positive assertion that the Supabase project reference is **not** the production project `fsyfuscyctoblubatcxe`.
- A positive assertion that the configured API URL and keys belong to the isolated test environment.
- A cleanup/reset mechanism and confirmation that it targets only the disposable environment.

Stop immediately if the environment check cannot prove isolation.

## 4. Main synthetic journey

Use fictional clinic `TEST Clinic - Al Obour`, fictional doctor `TEST Doctor D-01`, and synthetic coordinates inside a mock routing fixture. Use a test-only medicine catalog; do not create real prescriptions or medical advice.

### A. Patient booking

1. Patient P-01 signs in and selects Al Obour, a test specialty, a preferred time, and case difficulty `moderate`.
2. The search returns only active test clinics/doctors in the enabled test area.
3. Patient sees clinic address, clinic coordinates/directions, doctor rating fixture, and consultation price.
4. Patient confirms the appointment once.
5. Assert appointment belongs to P-01, is assigned to D-01 and the selected clinic, stores the selected case difficulty, and has the expected status/price.
6. Assert a repeated submit with the same idempotency key does not create a second appointment.
7. Assert the doctor can see only the clinic address/location. Patient home address and GPS remain unavailable to the doctor; sharing flags remain false unless the patient explicitly enabled a separately authorized sharing flow.

### B. Doctor visit and prescription

1. D-01 opens only the assigned pending appointment and accepts/confirms it.
2. D-01 completes the synthetic visit and creates a test prescription with two fictional catalog items.
3. D-01 adds a follow-up date/note.
4. Assert another doctor, an unrelated patient, pharmacy, and courier cannot read or edit the prescription.
5. Assert P-01 can see the prescription and follow-up; pharmacy views receive only the minimum item/fulfillment information needed.
6. Assert the doctor cannot read patient home address or GPS from appointment, prescription, or related RPC responses.

### C. Two-pharmacy split and patient approval

1. PH-01 receives the initial allocation and quotes the item it has in stock.
2. PH-01 marks one requested item unavailable.
3. Only that missing item is forwarded to PH-02; already quoted/available items must not be duplicated or forwarded.
4. PH-02 quotes the missing item.
5. Patient P-01 sees the complete split, item prices, pharmacy names, and total, then explicitly approves it.
6. Assert no dispatch is possible before approval and before all accepted pharmacies mark their own items prepared.
7. Assert each pharmacy sees only its own assigned items and service area; neither pharmacy can see patient address/GPS, the other pharmacy's private quote data, or unrelated prescriptions.
8. Assert expired/rejected quotes and repeated callbacks cannot change an already approved split or duplicate items.

### D. Courier dispatch and delivery

1. Admin A-01 dispatches the approved order to C-01 in the test area.
2. The delivery contains ordered pickup stops PH-01 then PH-02 and the synthetic patient destination.
3. C-01 sees only the assigned job and destination. Other couriers cannot see it.
4. The routing mock returns a deterministic route and map distance. The server snapshots the map distance and test fee using the configured test price/km. GPS samples are audit-only and must not alter the invoice.
5. C-01 cannot skip, reorder, or repeat a pickup stop. Each pharmacy can confirm only its own handoff.
6. Simulate successful delivery, recipient confirmation, cash collection as a **test event only**, and proof upload to private test storage.
7. Assert proof is visible only to the patient, assigned courier, and active admin; not to doctor or pharmacies.
8. Assert courier share/platform fee/debt ledger entries reconcile exactly once. Retry completion and replay the same idempotency key; no duplicate ledger or cash event may be created.
9. Assert the unified courier debt limit is enforced atomically. A courier over the limit cannot start another job.
10. Assert route-provider timeout, malformed response, redirect, missing secret, and non-HTTPS endpoint fail closed without exposing coordinates or creating a live delivery.

## 5. Existing workflow RPC inventory to cover

The current database catalog exposes the following relevant workflow RPCs. Exercise them through the application/session context in the isolated environment; do not call server-only functions as a browser client.

| Journey segment | Current RPC surface |
|---|---|
| Patient booking | `create_patient_appointment_with_difficulty` (and legacy `create_patient_appointment`, which must remain appropriately restricted) |
| Doctor visit | `doctor_respond_to_appointment`, `doctor_complete_appointment`, `doctor_issue_prescription` |
| Patient history | `get_patient_appointment_history` |
| Pharmacy request and quotes | `patient_request_pharmacy_delivery`, `pharmacy_get_my_pending_quotes`, `pharmacy_submit_quote`, `pharmacy_get_my_accepted_orders`, `pharmacy_mark_quote_ready` |
| Patient split approval | `patient_approve_pharmacy_split` |
| Admin dispatch | `admin_get_available_couriers`, `admin_dispatch_pharmacy_order` |
| Courier job | `courier_get_my_delivery_jobs`, `courier_pickup_delivery_stop`, `courier_record_gps_sample`, `courier_report_delivery_issue`, `courier_complete_delivery` |
| Admin courier operations | `admin_get_failed_delivery_jobs`, `admin_reassign_failed_delivery`, `admin_record_courier_debt_payment`, `admin_get_courier_financials` |

The server-only `courier_start_delivery_server` path must remain callable only by its trusted Edge Function/service role. The browser-facing courier start RPC must not accept a client-invented map distance as the billing authority. Verify grants and caller identity before positive-path testing. Some functions have overloads; test the exact signature used by the app.

## 6. Required negative and concurrency scenarios

Run each case with the role named and with an unrelated identity:

- Anonymous and wrong-role reads/writes are denied for every tested RPC, table, and Storage object.
- Inactive, suspended, or unverified professional accounts cannot use operational portals or protected actions.
- Patient P-01 cannot read another patient's booking, prescription, address, delivery, or proof.
- Doctor D-01 cannot access an unassigned appointment or patient location.
- PH-01 cannot access PH-02's quote/items or patient location; reverse the test for PH-02.
- Courier C-01 cannot access an unassigned delivery, other courier ledger, or unrelated GPS samples.
- Support S-01 cannot access unassigned tickets, internal notes, or patient contact fields without explicit permission.
- Applicant cannot approve their own partner application, set their own role, or assign themselves as a courier.
- Admin settings are admin-only; a settings change affects new orders only and does not rewrite existing snapshots.
- Duplicate booking, quote submission, split approval, dispatch, pickup, completion, and payment retries are idempotent.
- Two simultaneous bookings for the same slot cannot both succeed.
- Two independent database sessions attempt courier start/debt payment/completion concurrently; debt limit and ledger invariants remain correct.
- A failed audit insert rolls back the corresponding privileged state transition.
- Storage rejects oversized files, unsupported MIME types, public access, and cross-role reads.

For the 28 authenticated-executable SECURITY DEFINER workflow RPCs, maintain a per-function evidence row for: valid role/owner success, wrong role, inactive role, unrelated record, anonymous denial, and idempotent retry where applicable. Do not revoke grants in bulk to silence advisor warnings.

## 7. Evidence and pass criteria

For every case, save only sanitized evidence:

- Test case ID, result (PASS/FAIL/BLOCKED), actor label, build SHA, migration set, browser/device, and timestamp.
- Expected vs actual status and sanitized response/error code.
- No bearer tokens, service-role keys, passwords, real personal details, prescription content, or exact patient coordinates in logs/screenshots.
- Database assertions should verify row ownership, role boundaries, state transitions, idempotency, and ledger arithmetic.
- UI evidence should cover Android Chrome on a low-end device profile and desktop, including loading, empty, error, offline/retry, and session-expiry states.

A journey is **PASS** only when every positive and negative assertion passes in the isolated environment. Any missing service, untested role, skipped scenario, or manual-only assumption is **BLOCKED**, not PASS.

## 8. Cleanup

- Reset/destroy the disposable environment after exporting sanitized test results.
- Verify test identities, profiles, appointments, prescriptions, quotes, orders, delivery jobs, GPS samples, storage objects, and ledger rows are absent from the disposable environment after reset.
- Verify production was not contacted and production row counts/migration history were not changed by this test run.
- Retain only sanitized test reports and CI artifacts.

## 9. Release gates after this runbook

The synthetic journey is only one release gate. Official operation additionally requires:

1. All role/RPC/RLS/Storage tests and two-session concurrency tests to pass.
2. A controlled private HTTPS routing service and server-side secret, independently tested with synthetic coordinates.
3. Verified Auth redirect URLs, SMTP sender, password recovery, and session revocation.
4. Android/desktop acceptance, backup/restore rehearsal, monitoring, incident response, support staffing, and manual fallback.
5. Independent clinical, legal, privacy, licensing, and operational review; signed pilot-clinic/pharmacy/courier acceptance.
6. A separately reviewed and explicitly approved production deployment/migration plan. No production migration, deployment, SSO change, paid service, or real account provisioning is authorized by this runbook.

**Current disposition:** this runbook is prepared. The partner-onboarding disposable PostgreSQL CI is passing, but the full patient → doctor → two pharmacies → courier journey has not yet been executed. Do not describe the product as production-ready or start real patient/medicine operations.
