# Production migration history recovery

## What was recovered

The hosted `supabase_migrations.schema_migrations` ledger contains **49 applied migrations**. Its `statements` array retains the SQL statements for each applied migration, so the source files were reconstructed from that authoritative record rather than recreated from memory or inferred from the live schema.

- Restored: 49 applied migration files, matching all 49 hosted applied versions.\n- Added `20261224143000_restore_private_admin_schema_prerequisite.sql` after the live replay exposed a pre-existing production prerequisite: the `private` schema and `private.is_active_admin()` exist in production but are not created by any of the 49 recorded migration statements. The new idempotent migration records that prerequisite for clean rebuilds; it is a new local migration and has not been applied to production.\n- Added `20261225013240_restore_appointment_privacy_columns.sql` after the next replay exposed two appointment follow-up fields plus six privacy/location columns and five check constraints present in production but absent from all recorded migration statements. The migration reproduces the live column types, defaults, range/pair/share constraints, and keeps those fields unavailable to authenticated direct table reads.\n- Added `20261225021045_restore_delivery_job_runtime_columns.sql` after the replay exposed six delivery-job lifecycle/proof fields referenced by later courier RPCs but absent from the original delivery table migration. Their types and nullability were confirmed from production metadata.\n- Added `20261225021051_restore_patient_appointment_rpc.sql` after replay reached the case-difficulty migration and found that its dependency, `public.create_patient_appointment(...)`, was present in production but absent from all historical migration bodies. The function body and `service_role`-only execute grant were recovered from read-only production metadata.
- Added `20261225175757_restore_follow_up_notice_trigger.sql` after the local replay showed that `20261225175758_empty_search_path_server_functions.sql` alters `public.enqueue_follow_up_notice()` but the function was absent from the recorded migration statements. Its production definition, trigger attachment, and execute ACL were confirmed through read-only production metadata; the migration recreates the trigger function with an empty `search_path` and limits direct execution to `service_role`.
- Applied history versions: `20261216063838` through `20261225185003`.
- Each recovered file contains the corresponding ledger row's `statements`, joined in their stored order.
- The three ledger names that already embedded a former timestamp were normalized in the filename only; the leading 14-digit filename version matches the hosted `version`.
- The two early appointment migration files and the later delivery-settings migration were restored to the exact SQL retained by the hosted ledger. The previous repository copies had comment/wording differences; no extra SQL from those copies was carried forward.
- The duplicate local timestamp and the other mismatched local timestamps are removed by replacing the old migration paths with the canonical ledger-version filenames.

## Pending migration kept separate

The courier-ledger serialization migration was **not** present in the hosted applied ledger. It remains pending at `20261226130000_courier_ledger_serialization.sql` and is excluded from the full-history replay until its multi-session concurrency test passes.

## Safe verification after this PR

1. Check out the branch and run `supabase migration list --remote` against project `fsyfuscyctoblubatcxe`. The 49 hosted applied versions should line up with the 49 recovered files. The five reconciliation migrations for the private admin schema, appointment privacy columns, delivery-job lifecycle columns, patient booking RPC, and follow-up notification trigger are additional local migrations awaiting a separately reviewed production release; the courier-ledger serialization migration remains held for concurrency testing.
2. Review the restored SQL diff and confirm each file's timestamp is the corresponding hosted ledger version.
3. In a disposable local Supabase environment, replay the 49 hosted migrations plus the five newly recorded production-prerequisite migrations from an empty database, excluding the pending courier-ledger serialization migration.
4. Only after that, prepare a separate, reviewed production release plan.

## Production safety

This recovery changes **GitHub source files only**. It does not change `supabase_migrations.schema_migrations`, execute SQL, run `migration repair`, apply migrations, alter production data, or deploy anything. Do not use `db reset --remote`, `db push`, or `migration repair` as part of this recovery.
