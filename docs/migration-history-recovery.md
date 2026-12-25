# Production migration history recovery

## What was recovered

The hosted `supabase_migrations.schema_migrations` ledger contains **49 applied migrations**. Its `statements` array retains the SQL statements for each applied migration, so the source files were reconstructed from that authoritative record rather than recreated from memory or inferred from the live schema.

- Restored: 49 applied migration files.
- Applied history versions: `20261216063838` through `20261225185003`.
- Each recovered file contains the corresponding ledger row's `statements`, joined in their stored order.
- The three ledger names that already embedded a former timestamp were normalized in the filename only; the leading 14-digit filename version matches the hosted `version`.
- The two early appointment migration files and the later delivery-settings migration were restored to the exact SQL retained by the hosted ledger. The previous repository copies had comment/wording differences; no extra SQL from those copies was carried forward.
- The duplicate local timestamp and the other mismatched local timestamps are removed by replacing the old migration paths with the canonical ledger-version filenames.

## Pending migration kept separate

The courier-ledger serialization migration was **not** present in the hosted applied ledger. It remains pending and was moved to `20261226130000_courier_ledger_serialization.sql`, after the latest currently-applied hosted version. It must not be applied until its multi-session concurrency test passes.

## Safe verification after this PR

1. Check out the branch and run `supabase migration list --remote` against project `fsyfuscyctoblubatcxe`. The 49 applied versions should line up with the 49 recovered files; the courier-ledger serialization migration should be the only local-only pending version.
2. Review the restored SQL diff and confirm each file's timestamp is the corresponding hosted ledger version.
3. In a disposable local PostgreSQL/Supabase environment, replay all migrations from an empty database and run the repository's SQL/CI checks.
4. Only after that, prepare a separate, reviewed production release plan.

## Production safety

This recovery changes **GitHub source files only**. It does not change `supabase_migrations.schema_migrations`, execute SQL, run `migration repair`, apply migrations, alter production data, or deploy anything. Do not use `db reset --remote`, `db push`, or `migration repair` as part of this recovery.
