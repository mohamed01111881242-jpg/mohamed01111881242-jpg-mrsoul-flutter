# Production Acceptance Test Matrix (Synthetic/Staging Only)

Record each test with build SHA, database migration version, account role, device/browser, result, and evidence link. Never use real patient data.

## Authentication
- [ ] Patient self-signup from both booking and patient-account portals creates only one active patient profile; duplicate email and unconfirmed email paths are safe.
- [ ] Doctor/pharmacy/courier/diagnostic-center signup creates an application only; it does not grant a role.
- [ ] Applicant cannot update their own submitted role, identity, status, review notes, or reviewer fields.
- [ ] Admin cannot change applicant identity/requested role through the review UI or direct authenticated update.
- [ ] Admin can save a review note without changing a pending status; rejected requests cannot be reopened through the review screen.
- [ ] Admin approval is bound to the exact applicant user ID; no second identity is invited or created accidentally.
- [ ] Doctor provisioning reuses the applicant identity or explicitly rejects mismatched identities; pharmacy account provisioning has its own verified server-side path.
- [x] Doctor application requires at least one active specialty; submitted specialty IDs are checked against the active specialty catalog in disposable CI.
- [ ] Re-run the specialty validation against the live catalog after migrations are approved for staging.
- [ ] Pharmacy application requires a facility address and license number; diagnostic-center application requires a facility address.
- [ ] Admin review screen resolves specialty IDs to names and shows the facility address/license for verification.
- [ ] Existing patient profiles and patient-history conflicts are detected before any professional-role conversion; no patient data is orphaned.
- [ ] Admin approval uses a trusted server-side provisioning function and records who approved it.
- [ ] Rejected/suspended users cannot enter role portals or call protected RPCs.
- [ ] Login/logout/session expiry/reset link/reused link/wrong role are tested.
- [ ] Recovery email uses only approved redirect URLs and does not reveal whether an email exists.

## Booking and doctor
- [ ] Search returns only active doctors/clinics in enabled service areas.
- [ ] Slot list respects weekly schedule, date exceptions, attendance confirmation, timezone, and slot duration.
- [ ] Two concurrent patients cannot book the same slot.
- [ ] Patient case difficulty is visible only to authorized care participants.
- [ ] Doctor cannot read or infer patient home address/GPS from appointments.
- [ ] Doctor can accept/decline only assigned pending requests.
- [ ] Prescription creation is limited to assigned doctor and eligible appointment; items validate and write atomically.
- [ ] Follow-up date/note is visible to the patient; patient history and review eligibility are correct.

## Pharmacy
- [ ] Pharmacy sees only assigned quote items and area, never patient address/GPS or unrelated prescription details.
- [ ] Only missing items are forwarded to the next eligible pharmacy in the same service area.
- [ ] Prices, fees, stock and split totals are server-validated; patient explicitly approves split.
- [ ] Each pharmacy marks only its own accepted items prepared.
- [ ] Dispatch is blocked until every accepted pharmacy confirms preparation.

## Courier and finance
- [ ] Only assigned active courier sees the job and destination.
- [ ] Multi-stop pickup order cannot be bypassed or repeated.
- [ ] Route provider failure, low connectivity, permission denial, background suspension and GPS gaps are handled safely.
- [ ] Map route distance snapshot drives invoice; GPS samples are audit-only and server-computed.
- [ ] Debt limit is enforced atomically before assignment/start.
- [ ] Cash collection, recipient confirmation, proof image, failed delivery and reassignment are audited.
- [ ] Courier debt, courier share, pharmacy settlement and refunds reconcile without double counting.

## Admin, support, diagnostics, storage
- [ ] Only the single active admin identity can access admin actions; no client can self-claim admin.
- [ ] Admin settings changes validate ranges and create immutable audit entries.
- [ ] Every dashboard action has a success/failure state and updates live data.
- [ ] Support agent sees only assigned/authorized tickets; ticket events and attachments respect role access.
- [ ] Diagnostic center sees only its orders/results; patient sees own results; doctor access follows explicit policy.
- [ ] Private storage denies anonymous and cross-role reads; signed URLs expire; MIME, extension and size are checked server-side.
- [ ] Notification broadcast target counts match eligible active users; in-app delivery and read states work.

## Partner onboarding migration regression

CI evidence (2026-12-26): GitHub Actions runs [51811864358](https://github.com/mohamed01111881242-jpg/mohamed01111881242-jpg-mrsoul-flutter/actions/runs/51811864358), [51811872335](https://github.com/mohamed01111881242-jpg/mohamed01111881242-jpg-mrsoul-flutter/actions/runs/51811872335), and [51816222380](https://github.com/mohamed01111881242-jpg/mohamed01111881242-jpg-mrsoul-flutter/actions/runs/51816222380) passed both jobs on disposable PostgreSQL 16. They applied all seven branch migrations, including delivery-settings visibility hardening, ran catalog assertions, Deno type-checks for both partner Edge Functions, and behavioral checks for applicant/admin/service-role transitions, doctor/pharmacy/diagnostic-center provisioning, existing-patient rejection, courier review before type selection, immutable approved courier assignment, audit RLS, and normalized pharmacy-license uniqueness. This harness is intentionally not a full Supabase Auth or deployed Edge Runtime emulator; retain the remaining staging/live acceptance tests below.
- [x] Apply all six partner migrations in timestamp order to a disposable PostgreSQL 16 database; never use production as a test database. (CI runs 51811864358 and 51811872335)
- [x] Run `supabase/tests/partner_onboarding_catalog_assertions.sql`; it passes and remains read-only.
- [x] Verify pending -> reviewing -> approved/rejected transitions with a synthetic active admin.
- [x] Verify service-role-only provisioned transition preserves the original reviewer identity and timestamp.
- [x] Verify browser roles cannot read provisioning audit events outside the active-admin policy; audit writes are server-side only.
- [x] Verify courier assignment is optional while pending/reviewing, required at approval, and immutable afterward.
- [x] Verify diagnostic-center facility type/license constraints and normalized pharmacy-license uniqueness.
- [x] Verify existing patient profile blocks role conversion; doctor, pharmacy, and diagnostic-center records are provisioned inactive/unverified as applicable.
- [x] Verify audit trigger failure rolls back the decision update in the same transaction with a dedicated idempotency-key fault-injection test (`partner_onboarding_audit_atomicity.sql`); CI execution pending.

The fault-injection test passed in CI run 51816222380. It is intentionally isolated to disposable PostgreSQL: it creates a synthetic applicant, seeds a colliding audit idempotency key, attempts approval, and asserts the request remains in `reviewing` while the pre-existing audit row remains unchanged. This validates transaction rollback behavior for the decision trigger, not the live Supabase project.\n\n## Release and operations
- [ ] Full synthetic journey passes on Android Chrome and desktop.
- [ ] Low-bandwidth/offline/retry/duplicate-submit/session-expiry tests pass.
- [ ] Backups and point-in-time restore or documented recovery are rehearsed.
- [ ] Monitoring/alerts, incident response, support escalation and manual fallback are rehearsed.
- [ ] Legal, clinical, privacy, professional licensing, terms and consent reviews are signed off.
- [ ] Deployment rollback and database migration rollback/forward-fix plan is approved.

- [ ] Provisioning audit events are visible only to the active admin; browser sessions cannot insert, update, or delete events.
- [ ] Every provisioning preflight/provision/rollback attempt records application ID, applicant user ID, active admin actor, outcome, and a unique idempotency key; no secrets or clinical data are logged.
- [ ] Replaying the same idempotency key cannot create duplicate profiles, pharmacy records, specialty links, or invitations.

- [ ] Partner preflight rejects missing/invalid admin JWT and inactive/non-admin profiles.
- [ ] Partner preflight accepts only an application UUID and derives applicant identity/role/email from the stored application.
- [ ] Partner preflight blocks any existing profile, including patient profiles, without modifying it.
- [ ] Partner preflight detects email mismatch, missing/inactive doctor specialties, duplicate pharmacy license, and incomplete facility data.
- [ ] Partner preflight records only minimal check codes/outcomes in the audit table and fails closed if audit write fails.
- [ ] Partner preflight never creates Auth users, profiles, pharmacy/clinic rows, invitations, or role activations.

- [ ] Provisioning requires an explicit approved state; pending/reviewing/rejected applications cannot provision.
- [ ] Provisioning reuses the applicant's existing Auth identity and never sends a duplicate invite.
- [ ] Role profile and role-specific rows are created atomically with the audit success event.
- [ ] Doctor specialty links are active and exactly one specialty is primary; clinic and schedule setup remain separate.
- [ ] Pharmacy profile starts inactive/unverified with delivery disabled; duplicate normalized license numbers are rejected.
- [ ] Platform and pharmacy courier modes are distinct; pharmacy affiliation requires an active verified pharmacy with delivery enabled and admin assignment. Approval guard and admin selector enforce this; full courier provisioning path remains to be exercised.
- [ ] Diagnostic center profile starts inactive/unverified and requires document review.
- [ ] Concurrent provisioning requests cannot create duplicate role records (SQL row lock is implemented; simultaneous-session stress test remains).
- [x] Sequential retry after successful provisioning returns the existing profile and does not duplicate the profile, pharmacy-courier link, or success audit event (covered by `partner_onboarding_behavior.sql` in CI run 51805776310).
- [ ] Failure rolls back all DB writes and does not alter the applicant Auth identity.

- [ ] Pending partner request can only move to reviewing; direct approval from pending is rejected.
- [ ] Reviewing request can be approved or rejected only by active admin identity; decision is audited in the same transaction.
- [ ] Rejected and provisioned applications cannot be reopened or have their status changed through the review UI.
- [ ] Admin UI cannot manually select provisioned; only the future atomic provisioner may set that state.
- [ ] Courier approval requires explicit platform/pharmacy kind; pharmacy courier requires an active verified pharmacy selected by admin.
- [ ] Applicant cannot set courier kind or pharmacy affiliation during submission.
- [ ] Diagnostic center application requires organization name, address, facility type, and facility license number.
- [ ] Diagnostic center facility type is constrained to laboratory, radiology, or both.
- [ ] Preflight requires approved status and validates the new diagnostic/courier fields before returning ready.
- [ ] Bearer authorization parsing handles standard whitespace after the Bearer scheme.
