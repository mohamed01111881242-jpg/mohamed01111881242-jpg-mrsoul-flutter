# Security and end-to-end acceptance plan

Last verified against the live Supabase project: 2026-12-25.

## Purpose and release rule

This is the execution plan for the remaining release gates. It does not claim that role-based or end-to-end tests have passed. Run it only against a disposable local Supabase stack or an isolated test project populated exclusively with synthetic users and records. Do not create test users, orders, prescriptions, or delivery jobs in production.

The current live metadata snapshot is:
- Project status: `ACTIVE_HEALTHY`.
- Public tables: 48; RLS enabled: 48.
- Direct `anon` table grants: 0.
- Public `SECURITY DEFINER` functions: 42.
- Authenticated-callable public `SECURITY DEFINER` functions: 28.
- Anon-callable public `SECURITY DEFINER` functions: 0.
- All 28 authenticated-callable functions have an empty `search_path`.
- The 28 functions still require runtime positive/negative role tests; static metadata and source inspection are not substitutes.
- The production project currently has only one active admin profile and no synthetic role accounts.

## RPC authorization matrix

Each row must be tested with: (1) unauthenticated caller, (2) authenticated wrong-role caller, (3) inactive account of the expected role, (4) expected role with an unrelated record, and (5) expected active role with an owned/authorized record. The first four must fail without changing data; the last must succeed only when the scenario is valid.

| Expected role | RPCs |
|---|---|
| Admin only | `admin_dispatch_pharmacy_order`, `admin_get_available_couriers`, `admin_get_courier_financials`, `admin_get_dispatchable_orders`, `admin_get_failed_delivery_jobs`, `admin_reassign_failed_delivery`, `admin_record_courier_debt_payment`, `admin_set_doctor_review_visibility` |
| Doctor only | `doctor_complete_appointment`, `doctor_issue_prescription`, `doctor_respond_to_appointment` |
| Patient only | `create_patient_appointment_with_difficulty`, `get_patient_appointment_history`, `get_patient_doctor_directory`, `get_patient_doctor_slots`, `patient_approve_pharmacy_split`, `patient_request_pharmacy_delivery`, `patient_submit_doctor_review` |
| Pharmacy only | `pharmacy_get_my_accepted_orders`, `pharmacy_get_my_pending_quotes`, `pharmacy_mark_quote_ready`, `pharmacy_submit_quote` |
| Platform courier only | `courier_complete_delivery`, `courier_get_my_delivery_jobs`, `courier_pickup_delivery_stop`, `courier_record_gps_sample`, `courier_report_delivery_issue` |
| Admin or scoped support agent | `get_support_ticket_contact` — support agents must also have `view_patient_contact` and access to the specific ticket. |

Additional server-only rules:
- `courier_start_delivery_server` must remain non-executable by `anon` and `authenticated`; only the trusted Edge Function may invoke it with server credentials.
- The older `create_patient_appointment` and client-supplied `courier_start_delivery` RPCs must remain non-executable by `authenticated`.
- Trigger functions must not be callable through the public API.

## Required privacy tests

1. A doctor can see clinic/doctor address and location, but cannot read patient delivery address, patient delivery coordinates, or patient GPS samples.
2. A pharmacy can see only the items assigned to its quote and the service area; it cannot see the patient's delivery address, coordinates, phone, or unrelated prescription items.
3. A courier can see only jobs assigned to that courier and the stops belonging to those jobs.
4. A patient can see only their own appointments, prescriptions, pharmacy offers, delivery status, and delivery proof.
5. A support agent without `view_patient_contact` cannot retrieve patient contact data. An agent with that permission still cannot read tickets outside their assigned/access scope.
6. An inactive or unverified pharmacy cannot receive new quote assignments or mark a quote prepared.
7. A courier from another area, an inactive courier, or a pharmacy courier cannot start a platform delivery job.
8. Storage proof files are private; cross-user path guessing and reads must fail.

## Synthetic end-to-end scenario

Use a dedicated test fixture with one active patient, one active doctor, one inactive doctor, one active admin, two verified pharmacies in the same test service area, one unrelated pharmacy, one active platform courier, one inactive courier, one pharmacy courier, and one support agent with limited permissions. Use fake names, fake phone numbers, synthetic prescriptions, and synthetic coordinates only.

1. Admin enables a test clinic/service area and links the active doctor with a specialty, consultation price, weekly schedule, and attendance confirmation.
2. Patient searches the directory, sees the clinic location and consultation price, and selects an available slot.
3. Confirm booking is pending; a duplicate request for the same slot fails; a slot outside schedule, during a date exception, or without doctor attendance fails.
4. Doctor accepts the pending appointment. Another doctor cannot view or change it.
5. After the scheduled visit is valid, doctor completes the appointment and issues one prescription with 1–3 synthetic items and an optional future follow-up. A second prescription for the same appointment fails.
6. Patient requests delivery using synthetic destination coordinates. The first verified pharmacy receives the full item list but not patient address/location.
7. Pharmacy A quotes the available items and marks one item unavailable. Only that missing item is forwarded to Pharmacy B; Pharmacy B must not receive the other items.
8. Patient reviews the item-by-item split and prices. Reject approval when the split duplicates an item, omits an item without explicit partial acceptance, or includes a quote from another order.
9. Patient approves the selected split. No dispatch is allowed until all accepted pharmacies mark their quotes prepared.
10. Admin dispatches the job to an active same-area platform courier with exactly the accepted pharmacy stops, in the selected order.
11. Courier route start fails closed when private routing configuration is absent. In the isolated test stack, use a private mock route provider or local route fixture; never send test or patient coordinates to public demo routers.
12. Courier picks up stops in sequence. Out-of-order pickup and another courier's pickup fail.
13. Billing uses the map-route distance snapshot. GPS samples are stored only for audit; altering the client-supplied GPS distance must not change the delivery fee.
14. Delivery completion fails without all pickups, cash confirmation, recipient confirmation, courier-owned private proof file, or sufficient GPS audit samples when audit is enabled.
15. Successful delivery creates the correct ledger entries exactly once, updates the order/job state, and notifies the patient.
16. Repeated completion, duplicate dispatch, duplicate pharmacy quote submission, and replayed requests do not double-charge, double-credit, or create duplicate jobs.

## Courier ledger concurrency acceptance

Do not apply `20261225132000_courier_ledger_serialization` until this test is executed using two independent PostgreSQL sessions in an isolated database.

- Session A starts a delivery for courier X while Session B records a debt payment for courier X.
- Reverse the order in a second run: Session A records a debt payment while Session B starts a delivery.
- Run two delivery starts for the same courier concurrently.
- Confirm both paths lock the same courier profile row first and use the same lock order before reading/updating debt and reservations.
- Confirm the combined posted debt plus in-progress reservations never exceeds the configured limit.
- Confirm no duplicate ledger entries and no negative overpayment balance.
- Repeat with two different couriers to verify no unnecessary cross-courier blocking.

Record the database version, migration SHA, session transcripts, fixture IDs, expected result, actual result, and cleanup evidence. Roll back or reset the isolated fixture after each run.

## Read-only live metadata audit

Run `tests/security/rpc-metadata-audit.sql` against the target project to inspect function grants and `search_path`. This query is metadata-only. It does not prove runtime authorization.

## Additional acceptance gates

- Password reset: approved redirect URLs, SMTP delivery, expired/reused token rejection, generic response for unknown email, and no token leakage in logs.
- Browser: Android Chrome and desktop; small viewport; low bandwidth; offline/retry; duplicate submit; expired session; keyboard and screen-reader labels; loading/empty/error states.
- Recovery: backup restore, deployment rollback, failed delivery/manual handoff, incident response, and audit-log review.
- Clinical/legal/privacy: written clinic/pharmacy/courier agreements, licensing checks, patient consent, retention/deletion policy, incident contacts, and clinical workflow review.
- Launch operations: support escalation, service hours, pharmacy availability, courier cash reconciliation, refund/cancellation and failed-delivery process.

## Release decision

Do not mark the project production-ready until every required role test and end-to-end step has dated evidence, all critical security findings are closed or formally accepted by the owner, concurrency testing passes, private routing is configured and verified, and clinical/legal/privacy/operational approvals are documented. A synthetic demo may be shown with clear simulation labeling while these gates remain open.


## Additional live privacy metadata observations — 2026-12-25

Read-only inspection of production column grants and RLS policy definitions found:

- Authenticated clients have no direct SELECT column privilege for `appointments.patient_address_snapshot`, `appointments.patient_location_latitude`, or `appointments.patient_location_longitude`.
- Authenticated clients have no direct SELECT column privilege for `delivery_gps_samples.latitude` or `delivery_gps_samples.longitude`.
- `pharmacy_orders` has patient/admin SELECT RLS policies only; no pharmacy, doctor, or courier direct-read policy was found. Its delivery address and coordinates therefore must continue to be accessed through narrowly scoped patient/admin flows, not broad pharmacy reads.
- `delivery_jobs` SELECT policies are limited to admin, the assigned courier, and the patient who owns the linked pharmacy order.
- `delivery_stops` SELECT policies are limited to admin, related patient/assigned courier, and the explicitly assigned pharmacy courier.
- The appointment INSERT policy rejects patient address snapshots and patient GPS fields and requires the sharing flags to remain false.

These are catalog/privilege observations, not authenticated runtime tests. Verify them again after any policy or grant migration, and exercise each role with unrelated fixture records before launch.


## Partial production runtime smoke test — 2026-12-25

A read-only, rollback-wrapped SQL session simulated the existing active admin identity under the `authenticated` database role:

- 19 RPC calls for doctor, patient, platform-courier, and pharmacy workflows were denied with their expected active-role guard messages.
- Four admin read RPCs executed successfully, and the scoped support-contact RPC accepted the admin path (using a non-existent synthetic ticket ID, so no contact row was returned).
- The same smoke pass exposed a defect in `admin_get_dispatchable_orders()`: its aggregate orders by `pharmacy_quotes.created_at`, a column that does not exist. The live table uses `submitted_at`. A corrected read-only query using `submitted_at NULLS LAST, pharmacy name, quote ID` compiled and returned zero eligible orders.
- The test transaction was rolled back. No records, orders, prescriptions, settings, or schema were changed.

This is useful negative-role evidence for the active admin identity, but it does not test successful patient, doctor, pharmacy, or courier operations. The dispatch queue fix is proposed separately in PR #25 and has not been applied to production.


### Additional admin mutation negative-path checks — 2026-12-25

Four admin-authorized mutation RPCs were called inside a rollback-wrapped transaction with non-existent synthetic record IDs:
- `admin_dispatch_pharmacy_order` rejected a non-existent order.
- `admin_reassign_failed_delivery` rejected a non-existent failed job.
- `admin_record_courier_debt_payment` rejected a non-existent courier profile.
- `admin_set_doctor_review_visibility` rejected a non-existent review.

All four returned their expected validation errors and no records were changed. Together with the prior 19 wrong-role denials, this gives runtime negative-path evidence across all non-admin role groups and the admin mutation entry points. It still does not validate successful business mutations or the end-to-end workflow.


### Second timestamp regression found — 2026-12-25

A read-only scan of public function bodies found the same invalid `q.created_at` reference in `pharmacy_get_my_accepted_orders()`. The live `pharmacy_quotes` table has `submitted_at`, not `created_at`. The corrected pharmacy query shape was validated with a read-only `EXPLAIN` against the live schema. PR #25 now proposes fixes for both the admin dispatch queue and pharmacy accepted-orders portal. Neither fix has been applied to production.
