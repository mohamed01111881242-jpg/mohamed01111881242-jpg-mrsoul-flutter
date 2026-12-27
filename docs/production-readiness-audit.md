# Mawa3edak Pharma — Production Readiness Audit

Audit date: 2026-12-26 (UTC; refreshed after disposable PostgreSQL validation and live settings policy reinspection)
Environment: production Supabase project `fsyfuscyctoblubatcxe`; GitHub branches `mawedak-pharma-foundation`, `feature/partner-onboarding-requests`, and `feature/production-readiness-audit`; Vercel preview project `mawedak-pharma-roles-preview`.

## Executive decision

**NO-GO for real-patient production launch.** Keep real patient intake and live medicine delivery disabled until every P0 gate has test evidence.

## Verified live components

- Supabase project is `ACTIVE_HEALTHY`, PostgreSQL 17.12.
- Live migration history includes core schema, admin settings/audits, private attachments, notifications/reminders, diagnostic-center workflow, appointment privacy, prescription RPC, pharmacy quote workflow, courier dispatch/cash delivery, case difficulty/reviews, pharmacy preparation, courier route hardening, courier financial summary, and admin broadcast notifications.
- Production migration history does **not** include partner-onboarding migrations dated 2026-12-25 15:00 onward.
- Read-only catalog inspection confirms `public.role_applications` and `public.partner_provisioning_events` are absent in production. The partner UI and preflight Edge Function therefore cannot complete against the live database yet.
- Existing Vercel preview deployment reports READY; this is deployment status, not functional acceptance.
- In-app notifications and private file storage are implemented. SMS, WhatsApp, and push delivery are not established.
- Role-specific web portals exist. Native store-ready apps are not verified.

## Admin settings control-plane verification (read-only production inspection, 2026-12-25)

- Production contains the settings tables `commission_settings`, `delivery_settings`, and `notification_settings`, plus corresponding audit tables/triggers. The schema includes fixed clinic/pharmacy fees and a collection-enabled switch; delivery per-kilometre price, courier/platform split, unified courier debt limit, map billing source, minimum/maximum fee, booking and pharmacy-order switches, service area, GPS audit threshold, cash collection, sequential missing-item forwarding, and patient split approval; notification enablement, appointment/reminder switches, reminder offsets, recipient roles, and quiet hours.
- Read-only policy inspection confirms RLS is enabled on all three settings tables. Commission and notification settings have active-admin SELECT/UPDATE policies; commission updates additionally require `collection_enabled = false`. Delivery settings have active-admin policies, but also overlapping permissive UPDATE policies (an `ALL` policy plus a separate UPDATE policy); this is a security/performance cleanup candidate and must be reviewed with regression tests before any policy change. Delivery settings are currently readable by authenticated users, which should be checked against the intended disclosure model.
- Audit triggers are present for commission (BEFORE UPDATE), delivery (AFTER UPDATE), and notification settings (BEFORE UPDATE). This inspection verified trigger presence and policy definitions only; it did not execute updates or prove audit rollback/immutability behavior.
- The current admin dashboard's `settings` section is explicitly demo-only: its copy says it does not save changes and the displayed 85/15 split is hard-coded. The dashboard therefore is **not yet wired** to the live settings tables, despite the database structures already existing.
- No production settings were changed. Before connecting the UI, inspect the exact trigger/function bodies and validate constraints/ranges, ensure all writes are active-admin-only, retain cash collection disabled until the payment/settlement flow is accepted, and test audit creation plus rollback in a disposable database. Do not enable live collection or alter delivery prices as part of UI wiring.

### Settings constraints and function-body review (read-only)

- The live settings tables enforce singleton row `id = 1`. Delivery constraints enforce nonnegative per-kilometre/minimum/maximum fees and courier debt limit, both share percentages in 0–100 with their sum exactly 100, map-only billing distance, nonnegative GPS audit threshold, and sequential/manual-review pharmacy fulfillment. Notification reminder offsets are limited to 1–6 positive, non-null values no greater than 7 days. Clinic/pharmacy fixed fees are nonnegative; the live commission table explicitly constrains `collection_enabled = false`.
- The delivery table currently has two equivalent share-sum CHECK constraints (`delivery_settings_share_sum_100` and `delivery_shares_sum`). This is redundant schema, not a functional blocker; clean it only in a separately tested migration.
- Trigger bodies were inspected: commission and notification audit functions use SECURITY DEFINER and write old/new JSON plus actor; delivery audit runs as invoker and inserts into `admin_settings_audit` using `auth.uid()`. The commission audit trigger also updates `updated_at/updated_by`; notification audit sets `updated_at`. No UPDATE was executed, so audit success/rollback is not claimed.
- The admin settings page should use the same publishable-key + authenticated-session pattern as the existing admin notification/application pages, never a service-role key. It must verify the active admin profile on load, handle session expiry, validate values client-side for usability while relying on DB constraints/RLS as authority, and display saved/audit confirmation only after successful database responses.

## Partner onboarding — current verified state

- PR #15 contains the application schema, admin review flow, explicit approval, courier assignment rules, facility identity fields, audit trigger, preflight Edge Function, and branch-only atomic provisioner RPC/Edge Function. The latest courier approval guard explicitly rejects a null courier kind, requires a delivery-enabled pharmacy for pharmacy couriers, and the admin selector now lists only delivery-enabled pharmacies. It remains a branch/PR change, not production schema or deployed Edge Functions.
- PR #16 now includes a read-only catalog assertion script and a disposable PostgreSQL 16 CI integration job. Successful run #53 (`51805218827`) applied all six partner migrations in order, passed catalog assertions, Deno type-checks for both partner Edge Functions, and exercised applicant submission, active-admin review/approval, transactional audit, service-role provisioning for doctor/pharmacy/diagnostic center, rejection of existing patient profiles, applicant escalation rejection, approved courier assignment immutability, non-admin audit isolation, and normalized pharmacy-license uniqueness. Run #57 (`51805776310`) passed after rerunning the failed integration job against the latest partner implementation branch. It includes the courier review-transition regression test and rejects approval without an explicit courier type. The CI database is ephemeral and destroyed after the job; it is not the hosted Supabase project. On 2026-12-26, readiness-branch run `51811864358` and pull-request validation `51811872335` both passed. The complete disposable PostgreSQL job applied all seven partner/visibility migrations in order, passed catalog assertions and all listed behavior/RLS regression scripts; Deno type-checks and static migration/preflight checks also passed. The test harness remains isolated PostgreSQL 16, not hosted Supabase Auth or production.
- Production has zero pharmacy rows at the time of this audit; normalized pharmacy-license duplicate audit therefore has no live sample to evaluate. Do not infer that a future dataset is duplicate-free.
- Existing live schema has `profiles`, `pharmacies`, `doctor_specialties`, `medical_specialties`, and `pharmacy_couriers`; it does not have a standalone `doctors` or `couriers` table. The branch provisioner uses the profile and role-specific table design.
- The live courier profile trigger enforces service-area delivery enablement, courier model, area capacity, and pharmacy-courier linkage. The branch provisioner creates pharmacy_couriers linkage before any future activation; activation itself remains a separate admin-reviewed step.
- The preflight function remains preflight-only. The separate provisioner creates role profiles and linked records for approved applications, reusing the applicant's existing Auth identity; it does not create Auth users or invitations.

## Partner migration CI evidence (2026-12-25)

- GitHub Actions run #53 is green: [workflow run 51805218827](https://github.com/mohamed01111881242-jpg/mohamed01111881242-jpg-mrsoul-flutter/actions/runs/51805218827). Run #57 is validating the latest courier review-transition guard and regression test: [workflow run 51805776310](https://github.com/mohamed01111881242-jpg/mohamed01111881242-jpg-mrsoul-flutter/actions/runs/51805776310).
- Both static migration/preflight checks and the PostgreSQL integration job passed on run #57, including the courier transition regression.
- The PostgreSQL job uses a disposable PostgreSQL 16 service plus a minimal Supabase-compatible test harness (`auth.uid`, `auth.jwt`, `auth.role`, roles, profiles, pharmacies, and active-admin helper). It validates real PostgreSQL migration syntax, constraints, RLS policies, triggers, grants, and selected role transitions, but it is not a full Supabase Auth/Edge Runtime replica.
- No hosted Supabase schema/data/Auth settings were changed. No migrations were applied to production; no Supabase branch was created or billed.
- Remaining coverage: full Supabase-managed Auth/JWT behavior, deployed Edge Function runtime, courier-specific provisioning end-to-end, concurrent/idempotent provisioner stress tests, and the complete app journey remain unverified.

## Release blockers (P0)

| Gate | Current evidence | Required pass evidence |
|---|---|---|
| Authentication and recovery | PR #14 adds reset UI and patient signup but remains draft. A follow-up fix now creates the patient profile on first login after email confirmation, so the no-session signup path can complete; inline JavaScript syntax passed. Live SMTP, redirect allowlist, expired/reused reset links, and the full reset journey are not verified. | Test signup/login/logout/reset for supported roles, idempotent profile creation, expired/reused links and approved redirects. |
| Partner onboarding | PR #15 is not merged and migrations are absent from production. Existing doctor creation flow creates a new invite/profile; pharmacy-specific account provisioning is not verified. | Apply migrations in isolated DB, pass catalog assertions and RLS/transition tests, then implement identity-bound atomic provisioners per role. |
| Patient booking | DB RPCs and web page exist. | Synthetic multi-account tests prove schedules, attendance, area, conflict, cancellation, notifications, and doctor location privacy. |
| Doctor workflow | Prescription RPC and follow-up exist. | Prove ownership, completion, prescription validation, follow-up, correction policy, and patient visibility. |
| Pharmacy workflow | Quotes, missing-item forwarding, split approval, and prepared gate exist. | Two synthetic pharmacies prove missing-item forwarding, correct totals, patient approval, and no patient address exposure. |
| Courier delivery | Dispatch, ordered stops, cash/proof, debt limit, GPS audit, and route RPC exist. | Approved routing provider plus real-device GPS, interruptions, route failure, cash, proof, reassignment and settlement tests. |
| Admin control plane | Several admin pages/settings exist; not every action is proven connected. | Verify account approval, clinics, areas, pricing, delivery, notification settings, catalog, complaints, moderation and audit through UI. |
| Security and privacy | RLS/private bucket exist; advisor warnings remain. | Role-by-role table/RPC/storage matrix, no patient coordinates/address leakage, server-only secrets, and access audit. |
| Legal/clinical readiness | No signed review evidence found. | Egyptian legal/privacy review, clinician-approved content, licensing checks, consent, terms and retention policies. |
| Operations | Full multi-account journey and recovery drill unproven. | Support escalation, refunds, downtime fallback, incident response, backup/restore and reconciliation drill. |

## Security advisor snapshot

Existing warnings include leaked-password protection disabled, 28 authenticated-callable SECURITY DEFINER functions, and 28 multiple-permissive-policy performance findings. These require function-by-function review; do not blanket-revoke functions or merge policies without access regression tests.

## Location privacy and routing

- Keep patient destination hidden from doctors and pharmacies. Pharmacy receives only area and allocated items.
- Billing distance remains the approved map route snapshot; GPS samples are audit-only.
- Do not use the public OSRM demo endpoint for production patient coordinates or billing. Select a provider with approved processing terms, availability/SLA, rate limits, coverage and retention controls.

## Definition of done

A release is GO only when every P0 gate has evidence, no critical security issue remains, all synthetic journeys pass on Android Chrome and desktop, rollback is rehearsed, and legal/clinical/operational approvals are recorded.

## PR status

- PR #13 modern patient UI: previously open, not merged; re-check before release.
- PR #14 password recovery: draft; live Auth journey untested.
- PR #15 partner onboarding: draft; migration absent from production.
- PR #16 readiness audit: documentation, static guard, disposable PostgreSQL integration tests and catalog assertions; no live schema changes.


### Delivery settings visibility finding (2026-12-26)
A read-only policy inspection found that `delivery_settings_read_authenticated` used `USING (true)`, exposing operational and financial configuration (including courier debt limit and revenue shares) to any authenticated account. A follow-up migration on `feature/partner-onboarding-requests` drops that broad read policy and the redundant overlapping UPDATE policy; the existing active-admin-only ALL policy remains the single browser authorization path. This migration is included in the disposable PostgreSQL CI sequence and catalog assertions; disposable PostgreSQL runs `51811864358` and `51811872335` passed. It has **not** been applied to the live Supabase project. The read-only admin settings page can therefore only be considered access-controlled for commission/notification tables; delivery settings visibility remains a live-production finding until the migration is reviewed, tested, and explicitly deployed.


## Decision-audit atomicity regression (2026-12-26)

- Added `supabase/tests/partner_onboarding_audit_atomicity.sql` and wired it into the PostgreSQL integration workflow immediately after the standard approval/provisioning behavior test.
- The test seeds a colliding decision-audit idempotency key in the disposable database, attempts an otherwise valid courier approval as the synthetic active admin, and verifies the unique-key failure leaves the application in `reviewing` and preserves only the pre-existing audit row.
- Initial CI run #89 exposed a test-fixture omission (courier approval requires an explicit `courier_kind`); the fixture was corrected to use `platform`, not a production code change.
- CI run #92 [51816222380](https://github.com/mohamed01111881242-jpg/mohamed01111881242-jpg-mrsoul-flutter/actions/runs/51816222380) passed both jobs, including the new fault-injection test and all existing partner migration, catalog, RLS, Deno type-check, and provisioning tests.
- This is PostgreSQL 16 disposable-harness evidence only. No hosted Supabase migration, data, Auth setting, Vercel deployment, or PR merge was performed.


## Admin settings audit-history view (2026-12-26)

- Expanded `prototype/admin/settings.html` with an admin-only, read-only view of the latest 20 settings audit events across delivery (`admin_settings_audit`), commission, and notification audit tables.
- Confirmed the live audit-table column names through read-only schema inspection. The UI uses separate column selections because only the delivery audit table has `setting_table` and `setting_id`.
- Confirmed live SELECT RLS policies on the three audit tables require an active admin profile. The page revalidates the authenticated user and active-admin profile before each settings/audit load; it does not offer update/delete controls.
- Added `scripts/validate-admin-settings.mjs` to check inline JavaScript syntax, active-admin revalidation, audit sources, and the read-only guard. It is included in CI.
- CI run [51821716434](https://github.com/mohamed01111881242-jpg/mohamed01111881242-jpg-mrsoul-flutter/actions/runs/51821716434) passed both jobs, including the new settings-page safety smoke check and all PostgreSQL partner/RLS tests.
- The settings page remains a branch-only change and has not been deployed. Browser login, actual audit-row display, and settings update/rollback behavior have not been exercised with a real admin session. Settings remain intentionally read-only until dedicated write-path tests and production RLS remediation are approved.


---

## Superseding live verification — 2026-12-25 18:05 UTC

This section supersedes earlier statements in this document that the partner-onboarding migrations and functions were absent from production. A fresh read-only inspection of the linked production Supabase project was completed after the migrations and function deployments.

### Current source and CI state
- PR #1 restored the prototype source to `main`; PR #19 synchronized password recovery and partner onboarding source/tests to `main` (merge commit `f34d7cdc064bdc62cf540de0700c5edb3344a915`).
- PR #5–#9 security/routing changes are present in the default source. PR #17 integrated the partner onboarding source and acceptance tests into the foundation branch; PR #19 synchronized those files to `main`.
- PR #17 passed both `Partner onboarding migration guard` and `Mawaedak prototype validation`. PR #19 passed `Mawaedak prototype validation`.
- A new Vercel Preview for the `main` merge is READY. The existing Vercel SSO protection remains enabled; automated unauthenticated page fetches return `login_required`. Do not describe the preview as public.

### Current production Supabase verification
- Project status: `ACTIVE_HEALTHY`.
- All 48 public tables have RLS enabled (48/48); none are missing RLS.
- Direct anon table privileges were removed and rechecked: zero public tables retain direct anon SELECT/INSERT/UPDATE/DELETE privileges.
- Seven server/trigger SECURITY DEFINER functions have an empty search_path and are not executable by anon or authenticated users.
- A further catalog count found 28 SECURITY DEFINER functions callable by authenticated users; all 28 currently have an empty search_path. Their bodies include active-admin/support or role-specific authorization guards, but this is not a substitute for negative tests per function. Do not revoke these workflow RPCs in bulk.
- The private storage bucket `mawedak-private-files` is configured as private, with a 10 MiB limit and an allowlist of JPEG, PNG, WebP, and PDF.
- Live migration history includes partner application, admin approval, audit, facility verification, approved-assignment locking, atomic provisioning, and delivery-settings visibility migrations (versions 20261225173554 through 20261225173610, plus 20261225173509).
- `admin-preflight-partner-application` and `admin-provision-approved-partner` are ACTIVE; their deployed source content matches the current `main` files.
- The `role_applications` and `partner_provisioning_events` tables currently contain zero rows. The only profile role found is one admin; no patient, doctor, pharmacy, courier, or support test accounts exist.

### Courier route safety
- The `courier-start-delivery` Edge Function was redeployed with JWT verification enabled and a fail-closed private-router adapter.
- If `ROUTING_SERVICE_URL` and `ROUTING_SERVICE_TOKEN` are missing/invalid, the function returns 503 before loading patient or pharmacy coordinates. Public OSRM/Valhalla demo hosts are rejected.
- No private router URL/token was verified in the project configuration. Therefore live courier route calculation and delivery start remain intentionally unavailable until an owner-controlled HTTPS router is provisioned and synthetic route tests pass.
- The courier ledger serialization migration (`20261225132000_courier_ledger_serialization`) is present in source but is not in live migration history. Its existing SQL regression is static; a real independent-session concurrency test remains a release gate.

### Remaining production blockers
1. Create synthetic patient, doctor, two pharmacies, courier, admin, and support accounts in an isolated environment; complete the full booking-to-settlement journey and negative role-access tests.
2. Complete the independent-session concurrency test for courier debt reservations before applying the serialization migration to production.
3. Provision and validate an owner-controlled private HTTPS routing service; keep courier delivery fail-closed until then.
4. Configure and verify Supabase Auth redirect URLs and reliable reset-email delivery before declaring password recovery production-ready.
5. Complete mobile browser QA, support workflow tests, storage authorization tests, backup/restore drill, and operational/legal/privacy review.
6. Keep real patient intake, medicine fulfillment, and real financial collection disabled until all critical gates are evidenced and separately approved.

### Remaining Supabase advisor warnings
- Leaked-password protection is disabled on the current plan. Do not upgrade or incur cost without explicit approval.
- 28 authenticated SECURITY DEFINER RPC warnings remain. Their role guards must be tested individually; do not silence the linter by removing intended workflow grants.
- Multiple permissive RLS policy performance warnings remain. Review and consolidate only with policy-equivalence tests; do not delete policies solely to silence the advisor.


## Follow-up live verification — 2026-12-25 (PR #21–#25)

- PRs #21, #22, #23, #24, and #25 are merged into `main`. This does not change the Vercel production branch `mawedak-pharma-foundation`.
- Production Supabase migration `20261225184516` applies the fix for the two quote-ordering RPCs. Both functions now use `pharmacy_quotes.submitted_at`. The admin dispatch RPC passed a rollback-wrapped positive admin execution test and returned zero eligible orders. The pharmacy RPC was not positively executed because there is no pharmacy account.
- Production migration `20261225185003` applies the three `role_applications` RLS init-plan optimizations. Rollback-only role simulation exercised positive admin INSERT/SELECT/UPDATE and negative non-admin SELECT/UPDATE/forged INSERT; no test rows remained afterward.
- PR #23's Deno router tests passed 4/4. The courier-ledger serialization migration was compiled and its static lock-order/privilege assertions passed inside a rollback transaction, but the migration remains unapplied pending a real independent-session concurrency test.
- Latest advisor findings: 28 authenticated-callable SECURITY DEFINER functions, 26 multiple-permissive-policy findings, 30 unindexed foreign keys, 47 unused indexes, one RLS-enabled/no-policy table (`delivery_gps_samples`), and leaked-password protection disabled on the current plan. All 28 authenticated-callable SECURITY DEFINER functions have empty search_path; zero are anon-callable. Do not bulk-revoke workflow RPC grants or remove policies solely to silence warnings.
- Production still has no patient, doctor, pharmacy, courier, or support accounts; no doctor-clinic assignments or real workflow records exist. No successful multi-role E2E test has passed.
- The private router URL/token and SMTP sender remain unconfigured. Password recovery remains unverified end-to-end.
- Vercel production remains on the existing READY `b98cad43` deployment with SSO enabled. The public demo is simulation-only; no new production deployment was created.
- No paid branch was created: the quoted development-branch price was $0.01344/hour. No paid setting or service was enabled.


## CI verification update — 2026-12-27 (PR #41, commit 4da5b7d0)

- GitHub Actions run [52098855249](https://github.com/mohamed01111881242-jpg/mohamed01111881242-jpg-mrsoul-flutter/actions/runs/52098855249) completed successfully: inline JavaScript checks, isolated Supabase rebuild of 62 migrations, migration-ledger verification, and appointment/prescription/pharmacy/courier/debt/storage/privilege regression suite all passed. The generic Capacitor Android debug APK was also built and uploaded.
- Role-app run [52098855274](https://github.com/mohamed01111881242-jpg/mohamed01111881242-jpg-mrsoul-flutter/actions/runs/52098855274) completed successfully. Patient, doctor, pharmacy, and courier Android debug APK artifacts were uploaded. These are debug/test artifacts, not signed production/store releases.
- The clean-rebuild gap for `profiles.courier_kind` was reconciled in source with migration `20261227180000_restore_profiles_courier_kind.sql` and a schema regression test. The migration has **not** been applied to hosted production.
- Read-only live inspection confirms the admin guard checks `auth.uid()`, active admin role, and has an empty search_path. All 28 authenticated-callable public SECURITY DEFINER functions have a fixed empty search_path; zero are anon-callable. Function-by-function negative role tests remain required.
- Live Supabase health check returned no critical health issues. Leaked-password protection remains disabled on the current plan; do not upgrade or incur cost without explicit approval.
- A Vercel lookup for PR #41 commit `4da5b7d0b139ce6996a80c1e4969dd4cbac3dbee` found no linked Vercel project/preview. The previously referenced preview URL did not resolve in the current Vercel scope. No Vercel project, deployment, production setting, or SSO setting was created or changed.
- Production release remains **NO-GO**: private HTTPS routing URL/token are not configured; no synthetic patient/doctor/two-pharmacy/courier/support accounts or full end-to-end journey exist; Auth email/reset and push/background notifications are unverified; independent-session courier-ledger concurrency, backup/restore, and legal/clinical/operational approvals remain open.
- PR #41 remains open as Draft. No production migrations, data, Auth settings, or live delivery settings were changed.
