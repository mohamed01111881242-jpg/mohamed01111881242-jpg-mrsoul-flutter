# Implementation status

Last reviewed: 2026-12-25

This document distinguishes deployed UI, database logic, and workflows that have actually been tested with real role accounts. A database object or screen alone does not mean an end-to-end workflow is complete.

## Deployed web pages

- Patient availability and clinic directory: `/prototype/patient/availability.html`.
- Admin dashboard: `/prototype/admin/dashboard.html`.
- Doctor appointments and attendance: `/prototype/doctor/appointments.html`.
- Support portal: `/prototype/support/index.html`.

The patient availability page is connected to Supabase. It calls:
- `get_patient_doctor_directory` for active doctors, specialties, clinic address/location, and consultation price.
- `get_patient_doctor_slots` for date-specific availability and attendance-confirmed slots.
- `create_patient_appointment` to create a pending appointment after server-side validation.

The patient page displays clinic directions. If the patient grants browser geolocation permission, the coordinates are used locally to estimate distance and open directions; the booking request explicitly sends no patient address or location to the doctor.

The doctor page supports sign-in, viewing appointments, clinic location, confirming or declining attendance for a clinic session, and now exposes accept/decline actions for pending appointment requests. Those actions call the `doctor_respond_to_appointment` RPC, which verifies the active doctor, locks the appointment row, and permits only pending-to-confirmed or pending-to-cancelled transitions. The new response flow has passed an unauthenticated-access rejection check but still needs a real doctor-account end-to-end test. The doctor page includes a prescription/follow-up form. The patient availability page collects case difficulty, computes visible rating averages/counts from doctor_reviews, and displays clinic directions. These screens and workflows still need real-account end-to-end verification.

The admin dashboard includes clinic management, doctor invitation and activation, doctor-clinic links and consultation prices, weekly schedules, date exceptions, platform couriers, pharmacy couriers, service areas, and delivery settings. These screens still require account-based verification.

## Database and server-side logic

- Core profiles, clinics, specialties, service areas, appointments, prescriptions, pharmacies, pharmacy quotes/orders, delivery jobs/stops, courier accounting, notifications, support, and diagnostic tables exist.
- RLS is enabled on the public tables reviewed.
- Appointment creation validates an active patient, active doctor and clinic, enabled service area, doctor attendance confirmation, weekly schedule, date exception, slot alignment, and duplicate booking. It creates a pending appointment and notification.
- Doctor invitation uses the `admin-create-doctor` Edge Function. Version 2 keeps JWT verification enabled, verifies the caller is an active admin, sends an email invitation, creates an inactive doctor profile, and allows the optional phone field to remain blank.
- Four Edge Functions are active for admin creation of doctors, couriers, pharmacy couriers, and support agents.

## Current test-data state

At the last database check:
- One active admin profile exists.
- The test clinic "عيادة موعدك فارما التجريبية" exists in Al-Obour and remains inactive.
- No patient account/profile has been created for the configured patient email yet.
- No doctor account/profile has been created for the test doctor email yet.
- No doctor-clinic links, schedules, attendance confirmations, appointments, prescriptions, pharmacies, delivery jobs, or support agents are registered.

No real patient-to-doctor booking or prescription-to-delivery cycle has been completed end to end.

## Not yet confirmed complete

- Create and verify the test doctor through the admin invitation flow; link the doctor to the inactive test clinic; add a test specialty, schedule, and attendance confirmation.
- Test booking with a real patient account and doctor account, including slot conflicts, attendance absence, date exceptions, notifications, and doctor response.
- Real-account end-to-end verification of patient case-difficulty capture and doctor-rating/review submission/moderation.
- Real-account end-to-end verification of patient appointment history, prescription creation/editing, and follow-up handling.
- Pharmacy onboarding and authenticated pharmacy screens/RPCs for quotes, item availability, missing-item forwarding, patient split approval, and order preparation.
- Courier assignment, multi-pharmacy pickup, route distance calculation, GPS audit, cash collection, proof of delivery, failure handling, and courier settlement.
- Support ticket lifecycle with real support-agent permissions and notifications.
- Full RLS/policy review and role-based tests for every exposed table and storage bucket.
- Verify all form actions and empty/error/loading states on mobile and desktop.
- Clinical, privacy, legal, and operational review before any real patient or pharmacy data is used.

## Operational constraints

- Use synthetic test data until clinical, legal, privacy, and operational reviews are complete.
- In-app notifications exist; SMS, WhatsApp, and push delivery are not established.
- No real payment collection, automatic deductions, or transfers are established.
- Map billing distance and GPS audit settings exist in the database, but a complete production delivery workflow has not been verified.
- Preserve existing production deployments and Supabase configuration. Never expose service-role secrets in browser code.


## Progress in `feature/doctor-prescription-followup` (2026-12-25)

- Added `doctor_issue_prescription`, a SECURITY DEFINER RPC with an empty search path. It verifies the signed-in active doctor owns the appointment, requires a confirmed/completed appointment, validates the follow-up date and medicine list, and writes the prescription and its items atomically.
- Revoked direct INSERT/UPDATE/DELETE/TRUNCATE on `prescriptions` and `prescription_items` from client roles; reads remain governed by the existing RLS policies.
- Added a doctor-side prescription/follow-up form and a patient medical-history page linked from the booking session.
- The migration was syntax/permission checked inside a transaction against the current project and rolled back. The check confirmed authenticated users cannot directly insert prescriptions/items, while the RPC is executable; a caller without an active doctor profile was rejected.
- **The migration has not been applied to the live database.** The branch has not been merged or deployed. No real patient/doctor end-to-end test has been performed.

## Remaining product work

- Pharmacy quote and preparation workflows, patient split approval, admin dispatch, courier pickup sequencing, route-based map billing, GPS audit capture, cash collection confirmation, and delivery completion now have code on the feature branch. They remain un-applied/un-deployed and have not passed a full real-account end-to-end test.
- Courier settlement/reconciliation views, pharmacy stock/availability maintenance, pickup dispute handling, refunds/cancellations, and delivery exception escalation still need implementation and policy review.
- Patient case-difficulty capture, doctor ratings/reviews, and patient appointment history are included in the merged baseline. Their complete patient/doctor account journey still needs end-to-end verification. Dependable SMS/WhatsApp/push notifications remain incomplete.
- Doctor attendance reminders/escalation and patient rebooking flow are not fully implemented.
- Support, diagnostics, admin management, storage permissions, and all exposed tables still require role-by-role security and end-to-end verification.
- The prototype route function currently uses the public OSRM demo endpoint; it must be replaced with an approved routing provider before real patient coordinates or production billing are used.
- Clinical, privacy, legal, and operational review is required before real patient or pharmacy data is used.

## Pharmacy quotation progress (2026-12-25)

- Added server-mediated patient request creation, pharmacy pending-quote retrieval, pharmacy quote submission, sequential forwarding of only unavailable items to the next verified pharmacy in the same service area, and patient approval of the selected pharmacy split.
- Pharmacy client roles cannot directly insert/update/delete pharmacy orders, quotes, or quote items; the RPCs enforce active patient/pharmacy ownership.
- Added a pharmacy quote portal. It shows only the assigned prescription items and area; it does not return the patient's delivery address to the pharmacy.
- Added patient UI to request medicine delivery with a delivery address, review pharmacy offers, and approve a full or partial split.
- The pharmacy migration was checked in a transaction against the current database; client direct-write privileges were confirmed false and the migration was rolled back. No production schema changes were made.
- The pharmacy migration, portal, and patient UI are on the feature branch only. No real pharmacy account or order has been used to run an end-to-end test.

## Still outstanding after pharmacy quotation

- Courier dispatch and route sequencing across selected pharmacies, including route-distance billing snapshots and GPS audit.
- Courier and pharmacy-courier screens for pickup/drop-off events, cash collection, proof of delivery, failed delivery, and settlement.
- Admin screens for reviewing pharmacy split/order lifecycle and dispatching jobs; current dashboard contains several visual sections without complete live workflow connections.
- End-to-end verification of patient case difficulty, live doctor ratings/reviews, full appointment history, reminders/escalation, and diagnostic/support workflows.


## Courier dispatch and delivery progress (2026-12-25)

- Patient delivery requests now require a delivery map pin; the coordinates are stored on the pharmacy order and are not returned by the pharmacy quote RPC or exposed to doctor appointment reads.
- Added admin dispatch RPCs and an admin dispatch page. Only an active admin can view approved orders, select an active platform courier in the same area, and create the ordered pharmacy pickup stops.
- Added a courier portal. At job start it gets the courier's current GPS position, requests a driving route from the public OSRM routing endpoint through the pharmacy stops to the patient, and submits the map distance for billing. The delivery job keeps the rate/share settings snapshot captured at dispatch.
- Billing uses map distance. GPS audit samples are accumulated server-side while the courier page is active; the browser may pause location tracking when backgrounded or the device screen is locked.
- Courier pickup must follow the stop sequence. Completion requires confirmation of cash collection, recipient details, and a photo uploaded to the private `mawedak-private-files` bucket.
- Added restricted read access to delivery proof for the patient, assigned courier, and active admin. Pharmacy and doctor roles do not receive patient delivery coordinates or delivery proof.
- Added courier debt-limit checks at job start and admin debt-payment recording. Ledger convention in this workflow: positive `platform_fee` increases courier debt, negative `debt_payment` reduces it; `delivery_share` is tracked separately.
- The courier migration was syntax/permission checked in a database transaction and rolled back. Client direct writes to delivery jobs, stops, courier ledger, and debt payments were confirmed disabled for authenticated users.
- **No courier migration has been applied to the live database.** No real courier account, pharmacy order, map route, cash payment, or proof upload has been tested end to end.

## Remaining before production readiness

- Run a complete end-to-end journey with dedicated test accounts for patient, doctor, at least two pharmacies, admin, and courier.
- Verify OSRM availability/rate limits in the target region; it is a public routing service, not a guaranteed production SLA.
- Add recovery/monitoring for GPS interruptions, route-provider failures, failed deliveries after pickup, refunds/cancellations, and pharmacy settlement reconciliation.
- Add visible patient delivery tracking and a complete admin courier finance/reassignment screen.
- End-to-end verify appointment case difficulty, doctor ratings/reviews, appointment completion/payment state, and reminders; complete a full role-by-role audit of every table, RPC, and storage policy.


## Courier dispatch and delivery implementation (feature branch only, 2026-12-25)

- Added an admin dispatch page that lists patient-approved orders, accepted pharmacy stops, and active platform couriers in the same area; it submits the stop sequence and selected courier to a server-side dispatch RPC.
- Added courier job actions for ordered pharmacy pickup, delivery issue reporting, cash-collection confirmation, recipient name/confirmation, and delivery completion.
- Added a server-side route-start Edge Function. It verifies the signed-in active platform courier, loads only that courier's assigned job, obtains the ordered pharmacy stops and destination, requests a driving route from the public OSRM demo endpoint, and passes the resulting distance to a service-role-only RPC. Direct authenticated execution of the old client-supplied-distance RPC is revoked by the new migration.
- Added a GPS audit-sample table and courier-only sample RPC. The completion RPC computes GPS distance from stored samples on the server; the caller-supplied GPS distance is no longer trusted. GPS remains audit-only and does not affect the map-distance invoice.
- The route endpoint sends the courier start, pharmacy stop, and delivery destination coordinates to the public OSRM demo service. This is prototype-only: before real patient data is used, replace it with an approved routing provider and disclose/obtain any required consent under the privacy policy.
- These migration and Edge Function files are on the feature branch only. They have not been applied/deployed to the live Supabase project. The courier page has not been tested with a real courier account, and no live delivery has been run.
- The public OSRM demo endpoint has no production SLA or guaranteed availability. Do not use this configuration for production billing without provider approval, rate-limit review, fallback behavior, and route-result monitoring.


## Pharmacy preparation gate and notification events (2026-12-25)

- Added a pharmacy portal view for patient-approved quotes and a server-side action for each pharmacy to confirm its accepted items are prepared.
- Admin dispatch lists only orders for which every accepted pharmacy quote is marked prepared. A database trigger independently blocks delivery-job creation if any accepted pharmacy quote is still unprepared.
- Courier pickup also verifies the corresponding pharmacy quote is marked prepared before recording collection.
- Extended the notification event-type constraint to include the pharmacy and courier events emitted by the new workflows. This was necessary because the live constraint previously allowed only appointment and system-alert event names.
- Added regression checks for pharmacy preparation authorization, direct-write denial, notification event types, and route/GPS permissions. These tests have not yet been run against a disposable database after the latest migrations.


## Courier financial review (feature branch only, 2026-12-25)

- Added an admin-only RPC that summarizes each platform courier's outstanding platform debt, accrued courier delivery share, completed deliveries, and last debt collection. The totals use separate correlated aggregates to avoid multiplying ledger balances across joined delivery/payment rows.
- Added an admin financial page linked from the dispatch screen. An admin can record a cash collection against the courier's platform debt with an optional receipt reference.
- The page displays courier share due separately; it does not initiate payouts or bank transfers. A payout/reconciliation workflow still needs an explicit business rule and approval.
- The financial migration and UI are branch-only and have not been applied/deployed or tested with a real admin/courier account.

- Added a shortcut to the courier financial review page from the main admin dashboard.


## Appointment difficulty and doctor reviews progress (2026-12-25)

- Added patient case-difficulty selection (simple/moderate/difficult) to the booking flow and a restricted database column; the doctor sees the selected level on the appointment.
- Added a doctor completion action. Issuing a prescription also marks the appointment completed, and the server prevents a prescription from being issued before the appointment time.
- Added one review per completed appointment, with a 1–5 rating and optional text. Patient-side appointment history supports review submission; the doctor directory shows average rating and count.
- Added admin review moderation (hide/show) without deleting the underlying review. Public client reads expose only review fields, not the reviewer's profile identity.
- Added an admin review moderation page and link from the admin dashboard.
- These additions are on the feature branch only and depend on the un-applied migration. No real patient/doctor review was created.

## Remaining product decisions / gaps

- Payment collection for the consultation is not integrated with a payment provider. No provider, merchant account, or payment fees have been authorized; do not mark a visit paid based on a client-side button.
- Appointment cancellation/refunds, patient notifications beyond in-app records, and reminder delivery need end-to-end verification.
- Review moderation currently has a basic hide/show screen; audit history and report/appeal handling remain to be added.


## Case difficulty, appointment history, and doctor reviews (feature branch only)

- The patient booking page collects a simple/moderate/difficult self-assessment and calls the server-mediated booking RPC that stores the selected value.
- The patient account page includes appointment history and a post-completion doctor review action. The patient may submit one 1–5-star review for a completed appointment.
- The doctor page can mark an eligible confirmed appointment complete before issuing a prescription.
- The admin review page can hide or restore a review; public doctor listing calculates average rating and count from visible reviews.
- These functions and UI are in the feature branch only. The migration has not been applied to the live database and the patient/doctor review cycle has not been tested with real role accounts.


## Final courier hardening additions

- Added a pharmacy preparation confirmation step after patient split approval. Admin dispatch now lists only orders for which every accepted pharmacy has confirmed preparation, and the pickup RPC independently enforces that confirmation.
- Moved route calculation out of the browser into the `courier-start-delivery` Edge Function. It validates the signed-in courier, reads the assigned job and stop coordinates server-side, obtains the OSRM driving route, and invokes a service-role-only database function. The service-role key is not sent to the browser; authenticated clients cannot call the server-only route RPC or submit their own billing distance.
- GPS audit samples are stored in a private table and the final delivery RPC calculates the GPS distance from those samples. Direct client reads/writes to the sample table are revoked.
- Final delivery now requires a proof image uploaded by the assigned courier into their own folder in the private storage bucket. The database verifies the path and file owner before marking the job delivered.
- Added an admin courier financial summary page separating platform debt from courier delivery-share totals, plus the existing debt collection action.
- These are still branch-only changes. The Edge Function has not been deployed, migrations have not been applied, and no production route, GPS trail, proof upload, cash collection, or pharmacy preparation has been exercised end to end.


## Live Supabase security review (2026-12-25)

- Supabase Security Advisor reports no critical findings at the time of review.
- Existing warnings include leaked-password protection being disabled, five authenticated-callable `SECURITY DEFINER` RPCs, and multiple permissive RLS policies (performance warnings). The four callable functions were inspected: doctor response checks active doctor ownership; patient directory/slots require an active patient and return constrained directory/schedule data; support contact requires admin or an authorized support agent with ticket access. These are intentional RPCs with an empty search path, but the advisor still flags their execution model.
- The new booking wrapper revokes authenticated execution of the older `create_patient_appointment` RPC. The remaining live warnings will not disappear until the branch migrations are applied and the Auth password setting is enabled.
- Leaked-password protection must be enabled in the Supabase Auth security settings by an authorized project admin. No live Auth setting was changed.
- The eight new branch migrations are not present in the live migration history; only the earlier appointment-privacy migrations are applied.


## Release sequencing and production compatibility review (2026-12-25)

- The currently deployed foundation patient booking page calls `create_patient_appointment`.
- Migration `20261225140000_case_difficulty_and_doctor_reviews.sql` revokes authenticated execution of that older RPC and grants the new `create_patient_appointment_with_difficulty` wrapper. The feature-branch patient page calls the new wrapper and falls back to the legacy RPC only when PostgREST returns `PGRST202` (the new function is not yet present); both paths send null patient-address/GPS fields. This allows a staged frontend rollout without prematurely breaking the currently deployed booking page.
- **Do not apply the branch migrations to the live database before deploying the matching feature-branch frontend.** Applying the new booking migration while the old Vercel frontend is still active would break existing patient booking requests.
- The live database currently has only the earlier appointment-privacy migrations; the eight feature-branch migrations are not recorded as applied. The live project has no disposable test branch available, and the latest branch regression SQL has not been run against an isolated database.
- The current route Edge Function sends courier-start, pharmacy-stop, and patient-destination coordinates to the public OSRM demo service. It is prototype-only; do not process real patient locations until an approved routing provider and privacy/consent approach are selected.
- Safe release order: complete isolated migration and role tests; coordinate database migration with the matching frontend release; deploy the route function only after routing/privacy approval; then run synthetic end-to-end tests for patient, doctor, pharmacies, admin, and courier.
- No database migrations, Edge Function deployments, Vercel deployments, or pull-request merges were performed during this review.


## Production rollout update (2026-12-25)

- PR #2 was marked ready and squash-merged into `mawedak-pharma-foundation` at commit `b98cad43aec5454b4f40534cfa2fb724b9a08c34`.
- Vercel production deployment `dpl_3F7DtbuB8CBc8CTdzTVHsLKFApTT` completed with state `READY` from that commit. Existing SSO protection remains enabled and unchanged.
- All eight workflow migrations were applied successfully to Supabase project `fsyfuscyctoblubatcxe`. Supabase recorded these migration history versions in execution order: `20261225021046`, `20261225021048`, `20261225021050`, `20261225021052`, `20261225021055`, `20261225021057`, `20261225021058`, `20261225021101`.
- A follow-up migration `revoke_delivery_guard_execute` was applied at history version `20261225021136` to revoke direct API execution of the pharmacy-preparation trigger function after the Security Advisor flagged it.
- SQL authorization regression scripts for doctor prescriptions, pharmacy quotes, courier dispatch, and doctor reviews were executed in rollback transactions using a synthetic authenticated identity. They passed the expected denial and privilege checks; no synthetic business records were retained.
- Post-migration grants were verified: anonymous users cannot execute the protected RPCs; authenticated users cannot call the legacy appointment or browser-supplied courier-distance RPCs; the server-only route RPC is not executable by authenticated users.
- The Security Advisor now reports no anonymous-callable SECURITY DEFINER warning for the new trigger. Remaining warnings include leaked-password protection disabled, 28 authenticated-callable SECURITY DEFINER functions (each workflow RPC performs role/ownership checks), and multiple permissive RLS policies flagged as performance warnings.
- The `courier-start-delivery` Edge Function remains intentionally undeployed because it sends courier, pharmacy, and patient coordinates to the public OSRM demo endpoint. Do not use that endpoint with real patient locations.
- No multi-account end-to-end test has been completed. No real patient, doctor, pharmacy, or courier accounts or records were created.
- GitHub Actions returned no workflow runs or commit statuses for the PR head SHA during this rollout; the PR description's prior CI statement was not independently reproduced.
- The Supabase migration API assigned execution-time version identifiers. The repository SQL filenames were renamed to match the exact versions recorded remotely, so future CLI migration checks do not treat these already-applied migrations as pending.


## Current routing safety status (2026-12-25)

- The live `mawedak-pharma-foundation` branch still contains the public OSRM demo URL in `courier-start-delivery`; that Edge Function is not deployed.
- A refreshed private-router implementation is proposed separately in draft PR #5, based on the current foundation branch. It requires `ROUTING_SERVICE_URL` and `ROUTING_SERVICE_TOKEN`, fails closed before loading delivery coordinates when either is absent, rejects known public demo hosts, and refuses HTTP redirects.
- The private router must be controlled by the project owner, use HTTPS, validate the bearer token, and return OSRM-compatible route JSON. No host, tunnel, URL, token, or Supabase secret has been configured.
- No route function deployment or live coordinate transfer occurred during this update. Use synthetic coordinates only until the private endpoint is independently tested.
- The earlier draft PR #3 was based on an older foundation revision and is now behind the current foundation branch; PR #5 carries the same safety change forward from the current branch. Neither PR is merged.
- This status update does not imply production readiness. Real-role end-to-end tests, Auth leaked-password protection, full policy review, and clinical/privacy/legal/operational approvals remain required.


## Superseding live implementation checkpoint — 2026-12-25

This section supersedes older historical statements above about the private-router PR being only a draft, the route function being undeployed, or the route function still using the public OSRM demo endpoint in the current deployed configuration.

- The source restoration and security/routing synchronization are now on `main` through the source restoration and synchronization PRs. Historical branch-only notes above describe earlier states, not the current main branch.
- The deployed `courier-start-delivery` Edge Function is active with JWT verification and a fail-closed private-router requirement. It does not start a route when the private router URL/token are absent, and it rejects known public demo routing hosts.
- No private routing host, HTTPS endpoint, or server-side routing token is configured. Therefore, real courier route start remains intentionally blocked. Do not send real patient coordinates to public OSRM/Valhalla demo services.
- The latest production review verified 48/48 public tables have RLS enabled and zero direct anon table grants. This does not replace per-role authorization tests for the 28 authenticated SECURITY DEFINER workflow functions.
- The courier-ledger serialization migration remains source-only and unapplied. Run a genuine two-independent-session concurrency test before considering it for production.
- The public demo is a synthetic simulation only. No complete real-account patient-to-doctor-to-pharmacy-to-courier workflow has passed.
- No paid service, SSO change, new production migration, real role-account provisioning, or real delivery activation is authorized by this documentation update.

**Current rule:** continue synthetic development and acceptance testing; keep live delivery disabled until private routing, role tests, concurrency tests, and all clinical/privacy/legal/operational release gates are complete.


## Follow-up production-readiness checkpoint — 2026-12-25

This checkpoint supersedes earlier status notes where they conflict with the verified results below. It does not declare the platform production-ready.

### Completed in this continuation
- PR #21 (handoff documentation), PR #22 (security/role matrix and synthetic acceptance plan), PR #23 (Deno courier-router unit-test workflow), PR #24 (role_applications RLS init-plan optimization), and PR #25 (pharmacy quote timestamp fix) are merged into the GitHub `main` branch. These merges did not merge or deploy the Vercel production branch `mawedak-pharma-foundation`.
- PR #25 migration was applied to Supabase production as migration history version `20261225184516`. Both `admin_get_dispatchable_orders()` and `pharmacy_get_my_accepted_orders()` now order pharmacy quotes by `submitted_at`, not the nonexistent `created_at` column. A rollback-wrapped admin smoke test confirmed the dispatch queue function executes; it returned zero eligible orders. No pharmacy account exists for a positive pharmacy-portal test.
- PR #24 policy optimization was applied as migration history version `20261225185003`. A rollback-only test exercised allowed admin insert/select/update and denied non-admin select/update/forged insert behavior. A post-test read confirmed zero retained synthetic role applications and all three optimized policies are present.
- PR #23's Deno workflow completed successfully with 4 tests passed and 0 failed.
- The courier-ledger serialization source migration was executed only inside a rollback transaction together with its static lock-order/privilege regression assertions. It compiled and the static assertions passed, but it remains unapplied in production because a genuine two-independent-session concurrency test has not been completed.

### Current production snapshot
- Supabase project remains `ACTIVE_HEALTHY`; all 48/48 public tables have RLS enabled. No direct anon table grants were found in the preceding catalog audit.
- Catalog audit: 42 public SECURITY DEFINER functions; 0 anon-executable; 28 authenticated-executable. All 28 authenticated-executable functions have empty search_path. Role-specific success paths still need real role accounts and end-to-end evidence.
- Supabase advisors now report no Auth RLS init-plan warning for `role_applications`. Remaining findings include 28 authenticated SECURITY DEFINER warnings, 26 multiple-permissive-policy performance findings, 30 unindexed foreign keys, 47 unused indexes, one RLS-enabled/no-policy table (`delivery_gps_samples`, intentionally RPC-only pending review), and leaked-password protection disabled on the current plan.
- Live production still has only one active admin profile, two clinic rows, and no patient, doctor, pharmacy, courier, support, appointment, prescription, or delivery records. There are no doctor-clinic assignments.
- The private courier router URL/token are still absent. The courier start function remains fail-closed; no real delivery can start.
- Supabase Auth redirect URL and real reset-email delivery remain unverified. No SMTP credentials were configured.
- Vercel production remains on the existing READY deployment from commit `b98cad43aec5454b4f40534cfa2fb724b9a08c34` on `mawedak-pharma-foundation`; SSO protection remains enabled. The separate public demo is simulation-only. No new production deployment was triggered by these GitHub main-branch merges.

### Cost and safety decisions
- A Supabase development branch quote was `$0.01344/hour`; no branch was created to preserve the zero-cost requirement.
- No paid upgrade, new service, domain purchase, SMTP setup, private router, role-account provisioning, SSO change, or real delivery activation was performed.
- Do not enable real patient intake, prescriptions, medicine fulfillment, or cash collection until the remaining gates are evidenced and approved.
