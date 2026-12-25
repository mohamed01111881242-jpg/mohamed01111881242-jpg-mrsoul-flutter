# Partner provisioning implementation plan

## Decision: do not reuse the existing invite-based functions

The existing `admin-create-doctor`, `admin-create-courier`, and `admin-create-pharmacy-courier` functions create a new Auth identity from an email address. A partner application already belongs to an Auth identity. Reusing those functions would either duplicate identity creation or fail on an existing email. The application ID must be the only client-supplied identity selector.

## Verified database shape (read-only inspection of current Supabase project)

- `profiles`: user_id, full_name, phone, role, area, is_active, courier_kind.
- `doctor_specialties`: doctor_profile_id, specialty_id, is_primary, is_active.
- `pharmacies`: profile_id, name, address, area, license_number, is_verified, is_active, phone, opening_hours, delivery_available.
- `pharmacy_couriers`: profile_id, pharmacy_id, created_by.
- `diagnostic_centers`: owner_profile_id, name, center_type, address, area, phone, is_verified, is_active, opening_hours.
- `clinics`: owner_profile_id, name, address, area, is_active, phone, opening_hours.
- `doctor_clinics`: doctor_id, clinic_id, consultation_price_piasters, is_active.
- No standalone `couriers` table exists; courier identity is represented in `profiles` and optional `pharmacy_couriers` affiliation.

## Required identity and approval contract

1. Edge Function requires a valid admin JWT and verifies `profiles.role='admin' AND is_active=true`.
2. Request body contains only `application_id` and a client-generated idempotency key. It must never accept applicant user ID, email, role, name, pharmacy ID, or profile ID as authority.
3. Server loads the application and the Auth user by the stored `user_id`; it compares Auth email with `contact_email`.
4. Application must be in the reviewed/approved state. A branch-only migration now adds the explicit approved state. Only a reviewed application may move to approved; provisioning remains a separate server-side transition.
5. Reject every pre-existing profile for that Auth user. Never mutate a patient profile into a professional profile.
6. Verify original submitted evidence and role-specific requirements; automatic checks are not a substitute for human review of licensing documents.
7. Create a single role profile and all role-linked rows in one database transaction. Use a narrowly scoped server-only RPC with execute permission only for service_role. RPC validates the application and admin actor again, locks the application row, enforces idempotency, and writes audit success in the same transaction.
8. Only after the transaction commits may the application become provisioned. Retries return the already-created result for the same idempotency key and cannot create duplicate records.
9. Never delete or recreate the applicant's Auth identity. Do not send another invite to the same email. Notify the already-registered identity only after successful commit.
10. All new professional profiles start inactive and unverified. Admin separately activates them only after documents and operational setup are complete.

## Role-specific record mapping

### Doctor
- Create `profiles(role='doctor', is_active=false)` for the existing applicant Auth user.
- Insert only submitted, active specialty IDs into `doctor_specialties`; exactly one primary specialty.
- No clinic or appointment schedule is created automatically. Admin must separately connect a verified clinic through `doctor_clinics`, set consultation price, and configure schedule/attendance.

### Pharmacy
- Create inactive profile and a `pharmacies` row with submitted organization name, facility address, area, phone, and license number.
- `is_verified=false`, `is_active=false`, `delivery_available=false` until human verification and operational setup.
- [x] Enforce unique normalized license number at the database layer. Migration `20261225210000_partner_facility_verification.sql` adds `pharmacies_license_normalized_uidx`; the disposable PostgreSQL CI confirms case/whitespace-normalized duplicates are rejected.

### Courier
- Create inactive profile with explicit `courier_kind`.
- Platform courier: no pharmacy link.
- Pharmacy courier: require an explicit verified pharmacy affiliation selected by admin; create `pharmacy_couriers(profile_id, pharmacy_id, created_by)`.
- The admin review screen now requires an explicit platform/pharmacy courier choice and selects only active, verified pharmacies for pharmacy-courier affiliation. Never accept a pharmacy ID from the applicant as trusted authority.

### Diagnostic center
- Create inactive profile and `diagnostic_centers` row with submitted organization name/address/area/phone.
- `is_verified=false`, `is_active=false`; human review of facility license remains mandatory.

## Blockers before coding the provisioner

- Add an explicit `approved` state or a separate approval record; current state constraint does not support approval.
- [x] Add admin-only courier type and verified-pharmacy affiliation selection.
- The applicant form now collects diagnostic facility type and facility license number; admin preflight validates both, while original document verification remains manual.
- [x] Add a database-level unique normalized pharmacy license constraint. CI applies the migration and verifies normalized duplicate rejection. Before production, still run a read-only duplicate audit against live pharmacy data before applying the migration.
- Confirm whether organization owners can own clinics and diagnostic centers simultaneously and whether one profile may own multiple facilities.
- [x] Run the five partner migrations against isolated PostgreSQL 16 in CI and verify catalog assertions, application submission, admin review/approval, audit trigger, service-role provisioned transition, RLS isolation, courier assignment immutability, and normalized license uniqueness (run `51802819297`).
- [ ] Implement a dedicated atomic provisioner RPC + Edge Function with row locking, idempotency, rollback, and one role-specific transaction; then add concurrent same-key/different-key tests.
- [ ] Confirm organization ownership rules for clinics and diagnostic centers before enabling multi-facility provisioning.

## Acceptance tests

- Non-admin, inactive admin, expired JWT, and missing JWT are rejected.
- Tampered application ID, applicant ID, role, email, or organization values cannot redirect provisioning.
- Auth email mismatch and missing Auth user block.
- Existing patient or professional profile blocks without any write.
- Pending/reviewing/rejected application cannot provision.
- Invalid/inactive doctor specialty blocks; duplicate specialties collapse; exactly one primary specialty.
- Pharmacy duplicate license blocks; pharmacy starts unverified/inactive with delivery disabled.
- Platform courier has no pharmacy link; pharmacy courier requires an active verified pharmacy and a single affiliation.
- Diagnostic center starts unverified/inactive.
- Concurrent same-key requests create one profile and one role record.
- Retry with same key returns original result; different key cannot duplicate a provisioned application.
- Any failure rolls back profile, role rows, status transition, and success audit atomically.
- Browser cannot execute the RPC or write provisioning audit events.
- No test changes a real patient account or sends an invitation.

## Current implementation status

The read-only preflight, atomic provisioner RPC, and `admin-provision-approved-partner` Edge Function are branch-only and not deployed. The new migration adds normalized diagnostic-center license uniqueness and keeps new pharmacy/diagnostic/courier records inactive/unverified. The migration is not applied to the live project. CI now checks both partner Edge Functions and applies the provisioning migration on disposable PostgreSQL; results are pending.


## New branch-only approval workflow
- Added an explicit `approved` state and admin-controlled courier assignment fields.
- Admin can approve only after moving a request to `reviewing`; the database trigger enforces allowed transitions and validates a pharmacy courier's selected pharmacy is active and verified.
- Approval/rejection decisions are written to the provisioning audit table in the same database transaction by an after-update trigger.
- The admin screen cannot manually select `provisioned`; that status is reserved for the future atomic provisioning transaction.
- Preflight now requires `approved` and checks pharmacy organization name, address, license duplication, diagnostic center type/license, and courier affiliation.
- The applicant form captures diagnostic center type and facility license; applicant-supplied courier affiliation remains prohibited.


## Work completed in the current iteration
- Approval state, transition guard, admin approval/rejection audit trigger, and server-only `provisioned` transition are authored in branch migrations.
- Admin review page supports approval and courier assignment; provisioned is display-only and cannot be selected manually.
- Applicant form now collects diagnostic facility type and license number.
- Preflight requires approved status and validates all available role-specific fields.
- Approved courier affiliation is immutable; platform/pharmacy courier requirements are enforced only when approving, so an application can enter review before final assignment.
- Admin/applicant page inline JavaScript syntax checks pass.
- The five migrations have passed disposable PostgreSQL 16 integration tests in CI. A defensive null-result guard was added to the read-only preflight. Deno type-check has now been added to the CI workflow and is pending its next run. These changes remain un-deployed and un-applied.
- Next implementation gate: atomic provisioner RPC/Edge Function with row locks, idempotency, rollback, and role-specific record creation. Do not reuse the invite-based account-creation functions because applicants already own Auth identities.
