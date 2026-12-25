# Anonymous API grants review

## Findings

The live database had RLS enabled on the public tables and no public/anon RLS policies, but the `anon` role still held direct table privileges on multiple public tables, including settings/audit tables, notifications, patient addresses, pharmacy and diagnostic tables, prescriptions, pharmacy quotes, and courier financial tables.

With RLS enabled and no matching anon policies, these grants did not by themselves demonstrate that anon could read or mutate rows. They were nevertheless unnecessary privileges and widened the impact of any future policy mistake.

## Proposed hardening

- Revoke all direct table privileges from `anon` across the public schema.
- Revoke all direct sequence privileges from `anon` across the public schema.
- Preserve all `authenticated` and `service_role` grants.
- Keep the migration additive and separate from the courier concurrency fix.

## Validation

- The current policy catalog was checked for policies targeting `anon` or `public`; none were found in the public schema.
- The migration and regression test were run inside a transaction against the linked database and rolled back. No persistent change was made.
- The regression test checks every public table/view/foreign table and sequence for remaining anon privileges, and fails if any anon/public RLS policy exists.

## Release notes

Draft proposal only. Review application flows and any public signup/onboarding requirements before merging. No live grants were changed by this review.
