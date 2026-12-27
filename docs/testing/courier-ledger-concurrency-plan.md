# Courier ledger concurrency test plan

## Current verified state

The isolated migration replay and static SQL assertions pass, but this is not a concurrency test. The hosted Supabase project must not be used for concurrency fixtures.

The production schema confirms that a realistic test needs linked rows across:

- `auth.users` and `public.profiles` (profile requires a real auth user id)
- `public.delivery_jobs` and `public.pharmacy_orders`
- `public.delivery_stops`
- `public.courier_ledger` and optionally `public.courier_debt_payments`

The actual start path is Edge Function `courier-start-delivery` -> service-role RPC `courier_start_delivery_server`. The function checks the authenticated user in the Edge Function, then calls the RPC with the courier profile id. The server-only RPC itself is intentionally not executable by `authenticated` or `anon`.

## Why a SQL-only two-session test is not yet safe to claim

A test that merely runs `SELECT ... FOR UPDATE` in two sessions would test PostgreSQL locking, not the production RPC. A meaningful regression test must invoke the same RPC concurrently, with two different assigned delivery jobs for one synthetic platform courier and a shared debt limit. The setup must also create the corresponding auth identity and satisfy all table constraints/triggers.

The current repository test is a static function-definition assertion. It does not create these linked fixtures and does not invoke two independent sessions. Do not label it a concurrency test.

## Required disposable-local test design

1. Start only the Supabase local stack in CI; never point this test at the hosted project.
2. Create synthetic auth identities and matching active platform-courier profiles in the local database only.
3. Create two synthetic approved orders, delivery jobs, and stop rows assigned to that same courier. Use settings snapshots that produce a known platform share for each job.
4. Seed a synthetic ledger balance just below the shared debt limit so either start can pass alone but both together cannot.
5. Open two independent PostgreSQL sessions and invoke `public.courier_start_delivery_server` concurrently for the two job ids.
6. Assert exactly one call succeeds, one fails with the debt-limit error, exactly one job becomes `in_progress`, and the combined ledger debt plus in-progress reserved platform shares never exceeds the limit.
7. Repeat with simultaneous debt collection versus start-delivery, and completion versus a second start, to verify the common courier-first lock order.
8. Tear down the disposable Supabase stack even on failure.

## Preconditions before implementing the executable harness

- Derive every required insert field and trigger prerequisite from the complete migration schema, not guessed defaults.
- Verify local test execution can call the server-only RPC as the database owner while retaining the production function body and grants. Do not weaken hosted grants to make the test pass.
- Keep synthetic fixtures isolated from hosted credentials and production identifiers.
- Capture both session outputs and assert final database state; do not rely only on exit codes.

## Current status

Blocked at fixture construction and a true independent-session runner. The production database was inspected read-only to identify the required relationships. No hosted rows, settings, migrations, or credentials were changed.
