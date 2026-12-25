# Mawaedak Pharma — release readiness and mobile QA

Reviewed: 2026-12-25

This is a readiness snapshot, not a declaration that the service is production-ready. Checks below were performed against the linked Supabase project and repository state on the review date. Re-run them before any release.

## Current deployed state

- The production Vercel deployment for commit `b98cad43aec5454b4f40534cfa2fb724b9a08c34` reports `READY`.
- The Vercel project retains its existing deployment protection. A READY deployment does not mean its `.vercel.app` URL is publicly accessible.
- Supabase project status: `ACTIVE_HEALTHY`.
- Four Supabase Edge Functions were listed as ACTIVE: `admin-create-pharmacy-courier`, `admin-create-support-agent`, `admin-create-courier`, and `admin-create-doctor`.
- `courier-start-delivery` is not deployed. The private-router change is isolated in draft PR #3 and is not deployed.
- No live patient, doctor, pharmacy, courier, or support-agent end-to-end journey has been established by this review.

## Database security snapshot

Read-only checks against the live database returned:

| Check | Result |
| --- | ---: |
| Public tables | 46 |
| Public tables with RLS enabled | 46 / 46 |
| Public tables without RLS | 0 |
| Public storage buckets marked public | 0 |
| Public SECURITY DEFINER functions executable by anon | 0 |
| Public SECURITY DEFINER functions executable by authenticated | 28 |
| Those 28 functions without an empty search_path | 0 |
| Patient address/GPS appointment columns granted to anon/authenticated | No rows returned |

The 28 authenticated-callable SECURITY DEFINER functions are RPC entry points used by patient, doctor, pharmacy, courier, admin, and support flows. A read-only static scan found a visible identity/role guard marker (`auth.uid()`, `private.is_active_admin()`, or the support-agent guard) in all 28; none lacked one. Admin-only functions call `private.is_active_admin()`, which checks the current authenticated user against an active admin profile. This is a useful control check, not a line-by-line security audit or proof against every authorization flaw.

The Supabase advisor still reports:
- Leaked-password protection is disabled. Enable it in Supabase Auth settings before real accounts are onboarded.
- 28 authenticated-callable SECURITY DEFINER functions. This warning is not fixed by revoking all EXECUTE grants: the application uses these RPCs. Review each function's authorization and data returned; do not revoke them indiscriminately.
- Multiple permissive RLS policies on several tables. These are performance warnings and may represent separate admin/participant/role access paths. Do not delete policies without consolidating and regression-testing their logic.

## Privacy invariants to preserve

- A doctor may see the clinic's address and location so the patient can navigate to the clinic; the patient's home address and GPS must not be exposed to the doctor.
- Appointment address/GPS snapshot columns are not directly granted to anon or authenticated roles.
- Pharmacy quote views should reveal only the medicine/order details assigned to that pharmacy, not the patient's delivery address.
- Do not send patient, courier, or pharmacy coordinates to public OSRM/Valhalla demo services.
- Use synthetic coordinates for route tests until a controlled router is deployed and verified.

## Courier routing release gate

Draft PR #3 (`feat/free-private-routing-adapter`) removes the hard-coded public OSRM demo endpoint. The Edge Function fails closed before reading delivery coordinates unless `ROUTING_SERVICE_URL` and `ROUTING_SERVICE_TOKEN` are configured. It expects an HTTPS OSRM-compatible Route API and a bearer-token gate at the controlled endpoint.

Still required before enabling live courier dispatch:
1. An already-owned always-on host with sufficient resources and internet access, or another explicitly approved zero-cost controlled host.
2. A self-hosted OSRM engine using an appropriate local OSM extract; do not process the whole planet for the Al-Obour pilot.
3. HTTPS termination, firewalling, and bearer-token validation in front of OSRM.
4. Supabase function secrets set by the project owner; never commit the token to Git.
5. Synthetic-only tests proving authenticated access, route distance parsing, invalid response handling, timeout behavior, and safe failure when the router is unavailable.
6. Review and explicit approval before merging PR #3 and deploying the function.

If no always-on computer is available, keep route start and real courier dispatch disabled. Do not substitute straight-line distance, a public demo endpoint, or a paid service.

## Mobile-first manual QA checklist

Run these checks using synthetic accounts and data only. Record pass/fail and screenshots without exposing secrets or real patient data.

### Patient
- [ ] Sign up/sign in and complete patient profile.
- [ ] Browse active clinics/doctors and confirm clinic address, map location, consultation price, and available slots display correctly.
- [ ] Confirm the patient's own address/GPS is not shown on the doctor-facing page.
- [ ] Try booking with unavailable slot, inactive clinic, missing attendance confirmation, and past date; each must be rejected with a clear message.
- [ ] Book an available slot and verify it appears in patient history.
- [ ] Verify case difficulty, prescription, follow-up, review, and pharmacy-order states when the corresponding screens are enabled.

### Doctor
- [ ] Sign in as an active doctor and verify only that doctor's appointments are visible.
- [ ] Confirm attendance, accept/decline a pending request, and verify illegal status transitions are rejected.
- [ ] Verify prescription and follow-up creation is restricted to the doctor assigned to the appointment.
- [ ] Confirm the doctor sees clinic directions but not the patient's delivery address or home GPS.

### Pharmacy
- [ ] Verify an active, approved pharmacy sees only its own assigned quote requests.
- [ ] Submit prices and unavailable-item responses; verify only missing items are forwarded to the next eligible pharmacy.
- [ ] Approve the pharmacy split as the patient and verify the selected prices/items.
- [ ] Mark each accepted quote ready and verify dispatch remains blocked until every selected pharmacy is ready.
- [ ] Confirm pharmacy screens never reveal the patient's delivery address.

### Courier and admin
- [ ] Verify an assigned courier sees only its own jobs and stops.
- [ ] Verify pickup order, GPS audit, cash collection, delivery proof, issue reporting, and settlement with synthetic data.
- [ ] Confirm dispatch is blocked until all accepted pharmacy quotes are prepared.
- [ ] Verify admin-only dispatch, reassignment, financial, settings, and review-moderation actions reject non-admin accounts.
- [ ] Confirm patient/courier coordinates are not sent to any public routing endpoint.

### Support and responsive UI
- [ ] Verify support-agent permissions by capability, especially access to patient contact details.
- [ ] Test loading, empty, success, validation-error, network-error, and expired-session states.
- [ ] Test narrow Android viewport, keyboard overlap, scrolling, navigation, and touch targets.
- [ ] Test a desktop viewport after the mobile pass.

## Remaining launch blockers

- Real-account end-to-end testing for patient, doctor, pharmacy, courier, admin, and support roles.
- Full review of all exposed RLS policies, RPC authorization, and storage rules.
- Enable leaked-password protection.
- Verify every form/action and mobile/desktop empty/error/loading state.
- Controlled private routing host and synthetic route tests; otherwise courier dispatch remains off.
- Clinical, privacy, legal, and operational review before any real patient or pharmacy data is used.
- No real payment collection, automatic deductions, SMS, WhatsApp, or push delivery is established.

## Change safety

- PR #1 remains unmerged; do not merge without explicit approval.
- PR #3 remains draft and unmerged; do not merge/deploy until the private routing gate above is met.
- Do not change Vercel deployment protection or Supabase Auth settings without the required owner authorization.
- This document-only branch does not change production code, database schema, secrets, or deployments.
