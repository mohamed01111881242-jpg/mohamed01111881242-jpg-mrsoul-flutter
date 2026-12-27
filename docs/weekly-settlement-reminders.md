# Weekly settlement reminders

## Approved schedule
All times use `Africa/Cairo`:
- Thursday 11:00
- Thursday 13:00
- Thursday 17:00
- Thursday 21:00 (final reminder before midnight)

Recipients: active doctor profiles (clinic owners are represented by their doctor profile in the current account-role model), pharmacies, and platform couriers.

## Amount rules
- Doctors/clinics and pharmacies: only `commission_ledger` rows in `approved` state are due.
- Platform couriers: net balance from `platform_fee`, `debt_payment`, and `adjustment` entries.
- No reminder is queued when the due balance is zero or negative.
- Each recipient receives at most one reminder per Thursday slot. A unique dedupe key prevents duplicate inserts if the scheduler retries.
- The message includes the current due amount and explicitly states that the platform does not collect customer payments.
- A later slot recalculates the balance, so reminders stop automatically after the balance is settled.

## Delivery and activation boundary
The migration adds an in-app notification event and a database function:
`public.enqueue_due_weekly_settlement_reminders()`.

It deliberately does **not** create or enable a cron job, send Web Push, or change production data. Before scheduling, the project must pass isolated migration/regression tests, and the push/device prerequisites must be independently verified. The function is safe to invoke repeatedly; it only inserts a notification at one of the four exact Thursday Cairo minutes.

## Additional safeguards
- The current role enum has no separate clinic-owner role. Clinic commission rows are attributed to `clinics.owner_profile_id`; the reminder is delivered to that active owner's doctor profile.
- The reminder function only inserts notification rows. It does not create or settle commission/courier ledger entries, and it does not collect customer payments.
- A SQL regression asserts that no weekly settlement cron is installed before push/device readiness is confirmed.
