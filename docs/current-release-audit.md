# Mawaedak Pharma — current release audit

Reviewed: 2026-12-25  
Baseline: `mawedak-pharma-foundation`  
Supabase project: `fsyfuscyctoblubatcxe` (Free plan, ACTIVE_HEALTHY)

This document supplements older implementation notes. It records the current live state and the outstanding release gates; it does not authorize a merge, migration, deployment, or billing change.

## Live platform state

- The production Supabase project is healthy.
- The live migration history includes the core platform, appointment privacy controls, prescription/pharmacy/courier workflow, pharmacy-preparation gate, server-verified courier route RPC, and the delivery-guard execute revocation.
- All 46 reviewed public tables have RLS enabled. The private GPS sample table has no direct RLS policies and is intended to be accessed only through server-side code.
- Patient address snapshots and patient GPS columns are not selectable by ordinary authenticated users. The doctor booking view is limited to clinic address/location and appointment information; do not expose patient address or GPS to doctors.
- The Vercel prototype remains protected by the existing SSO setting. Do not describe it as anonymously public.
- No real patient, doctor, pharmacy, courier, or support-agent journey has been completed end to end.

## Open pull requests — not merged

| PR | Scope | Current state |
|---|---|---|
| #5 | Require a controlled private HTTPS routing service and bearer token; fail closed without it | Draft; CI passed; no private router URL/token configured |
| #6 | Serialize courier debt operations and reserve in-progress platform fees | Draft; CI passed; independent two-session concurrency test still required |
| #7 | Revoke unused `anon` table and sequence grants | Draft; CI passed; confirm no anonymous onboarding flow depends on these grants |
| #8 | Require active, correctly typed profiles for sensitive operational reads | Draft; CI passed; verify deactivation/support scenarios with role tests |
| #9 | Pin seven server/trigger SECURITY DEFINER functions to an empty search path | Draft; CI passed; ACLs remain server-only |

PR #3 is an older routing proposal superseded by PR #5; do not merge PR #3. PR #1 is a separate source-restoration proposal and remains unmerged. PR #4 is a documentation/QA proposal and remains unmerged. No PR in this list has been merged by this audit.

GitHub Actions workflow `Mawaedak prototype validation` completed successfully for PRs #6, #7, #8, and #9. This workflow type-checks the courier Edge Function and parses inline JavaScript in prototype HTML pages. A green run is not proof of SQL integration, real-role E2E, route-provider operation, or concurrency correctness.

## Current Supabase advisor warnings

The current issue scan reports warnings, not a clean bill of health:

- Leaked-password protection is disabled. Supabase Free does not provide this control; no plan upgrade or payment is authorized.
- 28 public SECURITY DEFINER functions are executable by `authenticated`. The database lint flags the execution model. A catalog scan confirmed these functions are not executable by `anon`; their bodies contain identity/role-related checks, but static markers are not a substitute for individual authorization review and role-based negative tests. Do not revoke all 28 blindly because several are intended authenticated workflow RPCs.
- 28 multiple-permissive-policy findings remain. Some policies intentionally separate admin and owner/participant access. Review overlap and query plans before consolidating policies; do not delete policies solely to silence the warning.

Seven server/trigger SECURITY DEFINER functions remain server-only and currently have non-empty search paths. PR #9 proposes setting their search paths to empty without changing their existing ACLs.

## Release blockers

1. **Private routing:** The currently deployed courier Edge Function still contains the public OSRM demo endpoint. Do not send real patient, pharmacy, or courier coordinates to public demo routing services. PR #5 contains the fail-closed private-router adapter, but no private HTTPS host, bearer token, tunnel, or Supabase secret is configured. Do not deploy the function until a controlled endpoint is available and synthetic route tests pass.
2. **Concurrency:** PR #6 has static regression coverage, but needs a true independent-session concurrency test using synthetic courier accounts and jobs.
3. **Role-based E2E:** Create an isolated test environment and synthetic accounts for patient, doctor, at least two pharmacies, courier, admin, and support. Test booking conflicts, attendance, prescriptions, pharmacy split/forwarding/preparation, dispatch, pickup order, map billing, GPS audit, cash confirmation, proof upload, exceptions, and support permissions.
4. **Frontend/database release sequencing:** The deployed patient page and the latest booking migration must remain compatible. Do not apply pending migrations before deploying their matching frontend, and do not deploy new frontend code against an incompatible schema.
5. **Business operations:** Consultation payment processing, refunds/cancellations, courier payout/reconciliation, pharmacy settlement, and reliable SMS/WhatsApp/push delivery are not established.
6. **Approvals:** Clinical, privacy, legal, and operational review is required before real patient or pharmacy data is used.

## Safe next sequence

1. Review PRs #5–#9 and resolve any review findings without merging automatically.
2. Obtain a controlled private routing endpoint and test it with synthetic coordinates only.
3. Run migrations and SQL regression tests in an isolated database; run the independent-session courier concurrency test.
4. Complete role-based E2E on synthetic accounts, including mobile empty/loading/error states.
5. Confirm frontend/database compatibility and obtain explicit approval for each merge, migration, secret change, and deployment.
6. Only after those gates, plan a controlled pilot in Al-Obour.

## Actions explicitly not performed by this audit

- No PR was merged or closed.
- No production migration, SQL write, Auth setting, secret, Edge Function, or Vercel setting was changed.
- No Vercel deployment or Supabase plan upgrade occurred.
- No real patient address, GPS location, prescription, or financial record was used.
