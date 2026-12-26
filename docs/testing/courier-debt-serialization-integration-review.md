# Courier debt serialization: integration review

## Verified application call paths

The courier app and admin settlement page were inspected on this branch.

- **Start:** `prototype/courier/index.html` calls `courier-start-delivery`. The Edge Function validates the bearer token with `auth.getUser`, resolves the active platform-courier profile by authenticated user ID, verifies the assigned job belongs to that profile, and calls `courier_start_delivery_server` with the server-resolved profile ID.
- **Completion:** the courier page uploads proof to the private bucket and calls `courier_complete_delivery` as an authenticated RPC. The database function derives the courier profile from `auth.uid()`, then locks profile before job.
- **Debt collection:** the admin settlement page calls `admin_record_courier_debt_payment` as an authenticated RPC. The database function calls `private.is_active_admin()`, then locks the courier profile before reading/writing ledger entries.
- No separate completion or debt-collection Edge Function exists in the inspected branch tree.

## Locking and reservation behavior

The consolidated migration `supabase/migrations/20261226130000_courier_ledger_serialization.sql` applies the same courier-profile-first lock order to start, completion, and collection.

- Start includes posted debt plus platform shares reserved by other `in_progress` jobs before accepting a new start.
- Completion posts the courier share and platform fee only after pickup, cash, recipient, proof, and GPS audit checks pass.
- Collection checks the current debt after acquiring the same courier profile lock.

PR #42 modifies the older `courier_start_delivery(uuid,numeric,numeric,numeric)` signature, not the Edge Function's actual `courier_start_delivery_server` path. Do not treat PR #42 as the fix for the live application path.

## Ledger-writer audit performed

The migration set was inspected for the courier ledger table and known financial functions. The table is created in the core delivery migration; the financial summary function only reads it. The consolidated serialization migration writes ledger rows in:
- `admin_record_courier_debt_payment` (negative debt-payment entry),
- `courier_complete_delivery` (courier share and platform fee entries).

The dispatch/start functions read the ledger and reserve in-progress platform shares; they do not post ledger rows. This is the set of writers identified in the inspected delivery-related migration files. A repository-wide audit of every SQL migration and every future administrative adjustment path is still required before claiming there are no bypass writers.

## Regression assertions added

The test `supabase/tests/courier_ledger_serialization.sql` now checks:
- admin-only authorization in the debt collection function,
- profile-before-ledger and profile-before-job lock ordering,
- in-progress platform-fee reservation,
- completion identity derived from `auth.uid()`,
- effective execute privileges expected by the application: server route RPC is service-role-only; completion and collection RPCs are authenticated-only (with authorization enforced inside the functions).

These are static definition/ACL assertions in isolated CI. They are not concurrent transaction tests.

## Remaining blockers before merge or production

1. The isolated CI replay with the strengthened assertions is running; review its final result before proceeding.
2. Verify effective ACLs and function definitions on the hosted Supabase project without applying any migration.
3. Verify deployed Edge Function source/configuration matches this branch.
4. Complete a full repository-wide audit of all ledger insert/update paths, including any admin adjustment/refund/reassignment features.
5. Add a local-only executable concurrency harness using two independent PostgreSQL sessions. Cover start-vs-start at the shared cap, start-vs-collection, and start-vs-completion; assert posted debt plus in-progress reservations never exceeds the configured cap.
6. Capture SQLSTATE/error outcomes and final ledger/job rows for each concurrency scenario.

## Safety status

No production migrations, data, grants, Edge Functions, or settings were changed. Isolated migration replay/static assertions do not prove concurrency safety or hosted-project parity. Do not merge or describe courier debt serialization as production-verified until the hosted ACL/source checks and independent-session concurrency tests pass.


## Hosted read-only verification (2026-12-26)

A read-only query against hosted project `fsyfuscyctoblubatcxe` returned these effective execute privileges:

| RPC | anon | authenticated | service_role |
|---|---:|---:|---:|
| `courier_start_delivery_server` | false | false | true |
| `courier_complete_delivery` | false | true | true |
| `admin_record_courier_debt_payment` | false | true | true |

The deployed `courier-start-delivery` Edge Function was retrieved and its `index.ts` and `router.ts` matched the branch source reviewed here. Its hosted status was ACTIVE and JWT verification was enabled.

The hosted migration ledger query returned no row for `20261226130000`; the serialization migration is therefore still not applied to production. No production DDL, data, grants, function deployments, or settings were changed during this verification.

The corrected privilege assertion was committed as `52ac4af4a3d0f5a2f718081afad634b99b427c76`. Workflow run `51989633795` is currently replaying the isolated migration set; its final courier assertion result must be checked before merge.

## Concurrency test status

A true two-session test of the application RPCs has not yet been run. This remains a release blocker. Do not interpret the read-only hosted ACL check, Edge Function parity, or isolated static SQL assertions as proof of race-condition safety.


## Final result for corrected validation run

Workflow run `51989633795` completed successfully on 2026-12-26:
- inline JavaScript / static application checks: success
- isolated Supabase replay: success
- courier ledger serialization SQL assertions: success (`DO` block executed)
- Capacitor Android debug APK build: success

The isolated replay applied the pending `20261226130000_courier_ledger_serialization.sql` and ran `supabase/tests/courier_ledger_serialization.sql` successfully. This validates migration compatibility and static function-definition/ACL assertions in a disposable local Supabase stack. It does not exercise concurrent transactions or prove race behavior.

The Android artifact is a debug APK, not a signed release package. It has not been installed and tested on physical devices in this run.

**Release blockers remain:** a real multi-session concurrency test using synthetic courier/job fixtures against the actual RPCs; end-to-end role-account tests; and a separately reviewed decision to apply migrations to hosted production. No production migration was applied.


## Next-step concurrency runbook

Added `docs/testing/courier-debt-concurrency-runbook-ar.md` in commit `3aaa1a3ea6c34f04c6a56a2d32681b20db199b68`. It defines isolated fixture prerequisites, the three two-session race scenarios (start/start, start/admin collection, start/completion), and pass/fail invariants. It is a runbook only: no concurrency test has been executed yet, because the required synthetic auth users, courier, jobs, pharmacy orders, storage proof, and GPS fixtures have not been provisioned in an isolated test stack.
