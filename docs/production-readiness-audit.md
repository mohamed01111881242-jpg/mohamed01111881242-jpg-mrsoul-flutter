# Mawa3edak Pharma — Production Readiness Audit

Audit date: 2026-12-25 (UTC; refreshed after partner-provisioning and patient-account review)
Environment: production Supabase project `fsyfuscyctoblubatcxe`; GitHub branch `mawedak-pharma-foundation`; Vercel preview project `mawedak-pharma-roles-preview`.

## Executive decision

**NO-GO for real-patient production launch.** The platform has substantial deployed database logic and a public web preview, but several end-to-end workflows, external dependencies, onboarding, account recovery, clinical/legal controls, and operational processes are not proven. Keep real patient intake and live medicine delivery disabled until every P0 gate below is evidenced as passed.

## Verified live components

- Supabase project status is `ACTIVE_HEALTHY`, PostgreSQL 17.12.
- Live migration history includes the core schema, admin settings/audits, private attachments, admin-managed notifications/reminders, diagnostic-center workflow, appointment privacy, doctor prescription RPC, pharmacy quote workflow, courier dispatch/cash delivery, case difficulty/reviews, pharmacy preparation, courier route RPC hardening, courier financial summary, and admin broadcast notifications.
- Live public schema includes appointments, clinics, profiles, specialties, schedules/attendance, prescriptions/items, pharmacies/quotes/orders, delivery jobs/stops/GPS samples/ledger/debt payments, diagnostic orders/results, support tickets/messages, notifications, workflow attachments, and admin/audit settings tables.
- Existing Vercel preview deployment reports READY. This proves deployment readiness only, not functional acceptance.
- In-app notifications and private file storage have implementation in the baseline. SMS, WhatsApp, and push notification delivery are not established.
- The project contains role-specific web portals. Native Android/iOS store-ready apps are not verified in this audit.

## Release blockers (P0)

| Gate | Current evidence | Required pass evidence |
|---|---|---|
| Authentication and recovery | PR #14 adds reset UI and recovery page but is draft; patient account portal now includes a self-signup control on the PR branch, and the booking portal already had patient signup. Live redirect allowlist, SMTP delivery, and real reset journey are not verified. | Signup/login/logout/reset/recovery tested for each supported role; profile creation is idempotent; expired/used links rejected; email templates and redirect allowlist confirmed |
| Partner onboarding | PR #15 adds application table/UI but is draft and migration is not in live history. The review UI was hardened to remove the manual `provisioned` status. Existing `admin-create-doctor` creates a new invite/profile rather than provisioning the already-registered applicant; `admin-create-pharmacy-courier` creates a pharmacy-linked courier, not a pharmacy account. No verified generic pharmacy-provisioning action is present. | Migration tested in isolated DB; applicant cannot self-activate or change review status; approval is tied to the exact applicant identity and invokes a trusted role-specific provisioning function; pharmacy creation is supported separately; audit event recorded |
| Patient booking | DB RPCs and web page exist | Synthetic patient+doctor test proves schedule, attendance, area, conflict, cancellation, notifications, and no patient GPS/address exposure to doctor |
| Doctor workflow | Prescription RPC and follow-up exist | Doctor ownership, appointment completion, prescription validation, follow-up, edit/correction policy, and patient visibility tested end to end |
| Pharmacy workflow | Quotes, missing-item forwarding, split approval, and prepared gate exist | Two pharmacy accounts prove only missing items forward, prices/splits are correct, patient approval is required, and pharmacy never sees patient delivery address |
| Courier delivery | Dispatch, ordered stops, cash/proof, debt limit, GPS audit, and server route RPC exist | Approved routing provider with contractual availability/privacy approval; real-device GPS interruptions, route failure, pickup order, cash receipt, proof upload, failed delivery, reassignment, and settlement tested |
| Admin control plane | Several admin pages/settings/RPCs exist; not every visible section is a connected action | Admin can manage users, approvals, clinics, areas, pricing, delivery settings, notification settings, catalog, complaints, review moderation, and audit history through UI; every button has a tested action |
| Security and privacy | RLS and private bucket exist; advisor has warnings | Full table/RPC/storage matrix tested with anon + each role; no patient coordinates/addresses leak to doctor/pharmacy; secrets remain server-side; incident/access audit verified |
| Legal/clinical readiness | No evidence of completed review in project records | Egyptian healthcare/privacy/legal review, clinician-approved content, professional credential checks, pharmacy licensing checks, consent, terms, privacy notice, retention/deletion and complaint process approved |
| Operational readiness | No full multi-account journey or live support/settlement test | Support rota, escalation, refund/cancellation, downtime/manual fallback, incident response, data backup/restore, monitoring and reconciliation drill completed |

## P1 launch-quality improvements

- Complete responsive and accessible UI states: loading, empty, offline, validation, retry, success, failure, session expiry, and confirmation for irreversible actions.
- Add patient-visible status timeline for booking, prescription, pharmacy quotes, split approval, preparation, courier assignment, pickup, en-route, delivery, and exceptions.
- Add audit logs for sensitive admin changes, profile activation/suspension, prescription access, exports, review moderation, financial adjustments, and failed delivery reassignment.
- Add idempotency and duplicate-submit protection to all financial/order/booking mutations.
- Add explicit refund, cancellation, partial fulfillment, substitutions, out-of-stock, failed pickup, failed delivery, and dispute states.
- Add notification retry/dead-letter visibility and admin-managed templates; clearly label in-app-only channels until external providers are configured.
- Add backup/restore rehearsal, uptime/error monitoring, alerting, and documented rollback for every release.
- Add Arabic-first UX review, keyboard/screen-reader labels, date/time-zone clarity, currency/piaster rounding, and low-bandwidth Android testing.

## Supabase Security Advisor snapshot

Current project issues include:
- Leaked-password protection disabled.
- 28 authenticated-callable SECURITY DEFINER functions. These are not automatically vulnerabilities: each must be reviewed for fixed search_path, explicit role/ownership checks, narrow grants, input validation, and data minimization. Do not blanket-revoke them because clients may depend on legitimate RPCs.
- 28 multiple-permissive-policy performance findings. Consolidate only after proving equivalent or stricter access semantics with role-based regression tests; do not merge policies blindly.

Required remediation: enable leaked-password protection in Supabase Auth settings; produce a function-by-function privilege matrix; verify every SECURITY DEFINER function's owner, search_path, EXECUTE grants, authorization predicate, and returned columns; then rerun the advisor.

## Routing and location privacy

- The server-side courier route function is present in the database, but its Edge Function deployment is intentionally withheld because the current implementation uses the public OSRM demo endpoint.
- Do not send patient destination coordinates to the public demo provider or use its result for production billing. Select a routing provider with approved data processing terms, availability/SLA, rate limits, regional coverage, and retention controls.
- Billing distance must remain the approved map route snapshot; GPS samples are audit-only. Patient destination remains hidden from doctors and pharmacies. Pharmacy receives only area and its allocated items.
- Document purpose, consent, retention period, access logging, and incident handling for courier GPS and delivery proof.

## Required test identities and fixtures (synthetic only)

Use a disposable/staging Supabase database and unique synthetic accounts for: one admin, two patients, one doctor, two pharmacies in the same service area, one platform courier, one pharmacy courier, one support agent, and one diagnostic center. Add synthetic clinics, specialties, schedules, attendance, stock/quotes, and orders. Never create these fixtures in production. Tests must prove both permitted access and denied cross-role access.

## Definition of done

A release is GO only when all P0 gates are marked PASS with test evidence and named owner/date, no unresolved critical security issue exists, all P0 journeys pass on Android Chrome and desktop, database and frontend releases are coordinated, rollback is rehearsed, and legal/clinical/operational approvals are recorded. A READY Vercel deployment or successful JavaScript syntax check alone is never sufficient.

## Current PR state at audit

- PR #13 modern patient-first UI: open, not merged.
- PR #14 password recovery: open draft, not merged; no production Auth config change.
- PR #15 partner onboarding: open draft, not merged; migration not applied to production. Manual `provisioned` state has been removed; secure applicant-linked provisioning remains unfinished.
- PR #14 now adds patient self-signup to `patient/account.html` as well as the recovery UI; JavaScript syntax passes, but Auth email confirmation and profile creation have not been tested end-to-end.

Do not merge drafts or deploy them to production until their documented gates are passed.
