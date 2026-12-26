# Courier debt serialization: integration review

## Verified application call paths

The courier application source and admin settlement page have now been inspected on this branch.

- **Start:** `prototype/courier/index.html` calls the `courier-start-delivery` Edge Function. `supabase/functions/courier-start-delivery/index.ts` validates the bearer token with `auth.getUser`, loads the active platform-courier profile by the authenticated user ID, verifies that the job is assigned to that profile, and calls `courier_start_delivery_server` with that profile ID. The profile ID is therefore derived server-side, not trusted from the request body.
- **Completion:** `prototype/courier/index.html` calls `courier_complete_delivery` directly through the authenticated Supabase client after uploading the proof-of-delivery object. The migration's replacement function derives the courier profile from `auth.uid()`, then locks that profile before locking the job.
- **Debt collection:** `prototype/admin/courier-settlement.html` calls `admin_record_courier_debt_payment` directly through the authenticated Supabase client. The migration's replacement function checks `private.is_active_admin()`, then locks the requested courier profile before reading and writing ledger entries.
- **No completion or debt-collection Edge Function** exists in the inspected branch tree; these two operations are direct authenticated RPC calls.

This confirms that the consolidated migration targets the actual start, completion, and collection RPCs. The start RPC is service-role-only in the current app flow and relies on the Edge Function's verified identity/profile binding. Completion and collection are authenticated RPCs with identity/admin checks inside the database functions.

## Locking and debt-limit behavior

The branch migration `supabase/migrations/20261226130000_courier_ledger_serialization.sql` applies the same courier-profile-first lock order to all three operations:

1. Start locks the active platform courier profile, then the assigned delivery job; it includes posted platform debt plus platform shares reserved by other `in_progress` jobs before accepting a new start.
2. Completion locks the authenticated courier profile, then the in-progress job; it posts the courier share and platform fee only after the cash/proof/stop checks pass.
3. Admin collection verifies an active admin, locks the target courier profile, then reads and records the payment against the ledger.

The old `courier_start_delivery(uuid,numeric,numeric,numeric)` function is not the start path used by the application Edge Function. PR #42's standalone change to that old signature is not a substitute for this consolidated server RPC migration.

## Remaining checks before merge

1. Verify the deployed Edge Function source/configuration matches this branch; the hosted project has not been changed by this review.
2. Inspect effective execute grants on `courier_start_delivery_server`, `courier_complete_delivery`, and `admin_record_courier_debt_payment` in a clean replay and in the hosted project. The migration says it preserves grants, but that is not a substitute for checking the effective ACLs.
3. Search all ledger writers, including administrative adjustments and any alternate completion/refund/reassignment path, to ensure they cannot bypass the shared profile lock.
4. Add an executable local-only concurrency harness using two independent PostgreSQL sessions. Test start-vs-start at the shared cap, start-vs-collection, and start-vs-completion; assert the final posted debt plus in-progress reservations never exceeds the configured cap.
5. Run the full migration replay and relevant Edge/Android checks after the harness is added.

## Safety status

No production migrations, data, grants, Edge Functions, or settings were changed. The successful isolated replay/static checks are not a real concurrency test and do not prove the hosted project has this migration. Do not merge or describe courier debt serialization as production-verified until effective grants, all ledger writers, deployed Edge Function parity, and independent-session concurrency tests pass.
