# Courier ledger serialization — validation notes

## What changed

- Debt collection locks the courier profile row before reading and reducing the ledger balance.
- Starting a delivery locks the same courier profile row before reading the ledger.
- Started deliveries reserve their calculated platform share against the unified courier debt limit until completion posts the platform fee to the ledger.
- Completing a delivery locks the courier profile row before posting the platform fee.
- The lock order is courier profile first, then delivery job, to keep start and completion paths consistent.
- Existing RPC grants are preserved; the server-only route RPC remains service-role-only.
- No existing financial rows are rewritten.

## Regression checks

Run `supabase/tests/courier_ledger_serialization.sql` after applying migrations in a disposable project. It checks the lock and reservation guards and confirms the server-only route RPC is not executable by anon or authenticated.

The test is a static guard regression, not a substitute for a two-session concurrency test.

## Required two-session test before production

Use a disposable database with a synthetic courier and synthetic delivery jobs. Set a small unified debt limit and use two independent database sessions:

1. Arrange a current ledger balance and two assigned jobs whose platform shares, individually, fit under the limit but whose combined shares do not.
2. Start both jobs concurrently using the server-only RPC from a service-role test harness.
3. Confirm only the first transaction that fits the remaining limit succeeds; the second must wait for the courier row lock and then fail after seeing the first in-progress reservation.
4. Arrange an existing ledger debt and attempt two simultaneous debt collections whose combined amount exceeds the debt. Confirm only the amount still owed can be recorded.
5. Race a completion against a new delivery start. Confirm the completion's platform fee is either counted in the ledger or the in-progress reservation is counted, never omitted or double-counted.
6. Verify a failed transaction leaves no partial payment, ledger, job, or order changes.

Do not run these tests against real courier accounts or production financial data.

## Remaining release gates

- The private routing endpoint is not configured. No host, URL, token, tunnel, or Supabase secret has been created.
- The courier route Edge Function has not been deployed. Do not use public OSRM/Valhalla demo services or fall back to straight-line distance.
- Real-role end-to-end tests remain outstanding for patient, doctor, pharmacy, courier, admin, and support.
- Auth leaked-password protection is unavailable on the current Supabase Free plan; no plan change or billing action is authorized.
- Review the remaining SECURITY DEFINER function bodies and RLS policies before production; advisor warnings alone do not establish an exploitable issue.
- Add covering indexes for foreign keys only after checking existing indexes and representative query plans.
- Complete clinical, privacy, legal, and operational approval before onboarding real patients.
