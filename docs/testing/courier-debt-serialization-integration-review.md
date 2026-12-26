# Courier debt serialization: integration review

## Verified function-path mismatch

The courier start flow used by the application is documented as:

`courier-start-delivery` Edge Function -> service-role RPC `public.courier_start_delivery_server`.

PR #42 currently replaces `public.courier_start_delivery(uuid,numeric,numeric,numeric)`. Its lock and debt check therefore do not prove protection of the application path. Keep PR #42 unmerged unless its caller is proven to invoke that exact signature, or the change is moved into the server RPC.

## Existing consolidated migration

The branch migration `20261226130000_courier_ledger_serialization.sql` contains the more relevant server-side implementation:

- `admin_record_courier_debt_payment`: locks the courier profile before reading and writing the ledger.
- `courier_start_delivery_server`: locks the courier profile before locking the assigned job; checks posted ledger debt plus platform shares reserved by all `in_progress` jobs; then marks the new job in progress.
- `courier_complete_delivery`: locks the courier profile before locking the in-progress job and posts the courier/platform ledger entries on completion.

This is the consistent courier-first lock order required to serialize collection, start, and completion. The static migration replay does not establish that the hosted project has this migration, nor that the application Edge Functions invoke these exact RPC signatures.

## Required integration checks before merge

1. Read the actual Edge Function source for start, complete, and admin collection; verify exact RPC names, argument names, and caller identity.
2. Verify the migration preserves existing execute grants and that server-only RPCs remain inaccessible to `anon` and `authenticated` where intended.
3. Ensure every balance-changing path uses the same courier-profile-first lock order. Search for any other ledger insert/update paths.
4. Add an executable local-only test with two independent PostgreSQL sessions calling the actual RPC concurrently. Assert one of two starts is rejected at the shared cap, and the final debt plus in-progress reservations stays within the cap.
5. Test start versus admin collection and completion versus another start. Capture SQLSTATE/message and final rows.
6. Run full migration replay and Android/Edge checks after the harness is added.

## Safety status

No production migrations, data, grants, or settings were changed. PR #42 remains draft. The current successful replay/static checks are not concurrency evidence. Do not merge or describe courier debt serialization as production-verified until the integration and independent-session tests pass.
