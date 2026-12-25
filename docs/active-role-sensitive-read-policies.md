# Active-role checks for sensitive operational reads

## Review finding

Several sensitive read policies relied on a profile ID matching `auth.uid()` but did not also verify that the profile was still active and held the expected role. This matters when a user's JWT remains valid briefly after an account is deactivated, and it reduces the chance that an unexpected cross-role profile reference grants access.

## Proposed changes

- Patient access to pharmacy orders, quotes, quote items, delivery jobs, and delivery stops requires an active patient profile.
- Pharmacy access to quote and quote-item data requires an active pharmacy profile and an active, verified pharmacy record.
- Courier access to delivery jobs and stops requires an active courier profile.
- Courier ledger and debt-payment history remains available to the owning courier role even after deactivation, so historical balances can still be reviewed and settled.

## Validation

- Migration and regression checks were executed together inside a transaction against the linked Supabase project and rolled back.
- No live policy was changed.
- The regression checks confirm the active-role conditions are present in the five operational read policies and that the two financial owner policies check the courier role.

## Review before merge

Verify that account deactivation should immediately hide open operational records from the deactivated user, and confirm that support workflows use their separate access policies. No patient address or GPS visibility is expanded by this proposal.
