# Mawa3edak Pharma — Al Obour Internal Medicine Pilot Readiness Plan

Status date: 2026-12-26  
Pilot area: Al Obour, Egypt  
Initial specialty: Internal Medicine  
Participant status: recruiting; no participant has been confirmed yet.

## 1. Current partner recruitment status

| Role | Current status | Required confirmation |
|---|---|---|
| Internal medicine doctor | Searching | Doctor explicitly agrees to a supervised test; clinic/working hours and test contact channel are confirmed |
| Pharmacy | Searching | Pharmacy explicitly agrees to receive synthetic prescriptions/quotes; a staff contact and test hours are confirmed |
| Courier | Searching | Courier explicitly agrees to a simulated pickup/drop-off workflow; availability and test contact channel are confirmed |

Do not record a person as confirmed until they explicitly accept. Names, phone numbers, medical credentials, and other personal data should be collected only when operationally necessary and stored in an appropriately access-controlled system—not in this document.

## 2. Recruitment sequence

1. Recruit one internal medicine doctor in Al Obour.
2. Recruit one licensed pharmacy in Al Obour willing to participate in a non-production test.
3. Recruit one courier willing to simulate pickup and handoff.
4. Agree on one common test window only after all three roles confirm.
5. Assign a coordinator to observe the test and record pass/fail evidence.

Suggested initial outreach:
- Doctor: request a short demonstration using a fictional patient and fictional appointment.
- Pharmacy: request a test of receiving a fictional prescription and returning availability/prices for dummy items.
- Courier: request a simulated task showing pickup confirmation, route-gate behavior, and handoff confirmation; no real patient location is used.

## 3. Safe test boundaries

- Use a dedicated non-production environment and test accounts for each role.
- Use synthetic patient profiles, fictional prescriptions, and dummy medicine items only.
- Never use real patient records, real prescriptions, or real delivery addresses during this dry run.
- Do not ask participants to share passwords, OTPs, or account recovery codes.
- Do not create accounts in production or change production database/security settings as part of recruitment.
- Keep patient address/location hidden from the doctor; the doctor-facing booking flow must not expose it.
- Keep delivery disabled unless the private routing service and its required secrets are configured and verified.
- Do not send patient coordinates to public routing providers. If the private router is unavailable, mark delivery as BLOCKED and test only the fail-closed behavior with synthetic data.
- No real medicine handoff, patient care, payment, or cash collection is part of this dry run.

## 4. Dry-run agenda (target: 45–60 minutes after all partners confirm)

1. Coordinator verifies the test environment and role-specific test accounts.
2. Patient role creates a fictional internal-medicine appointment request.
3. Doctor role views the request and accepts/declines it; verify only permitted patient details are visible.
4. Doctor role completes the fictional visit and issues a synthetic prescription.
5. Pharmacy role receives the synthetic prescription and returns a quote for dummy items.
6. Patient role reviews the pharmacy split and explicitly approves/rejects the synthetic quote.
7. Courier role attempts the simulated delivery workflow.
8. If private routing is not configured, verify the delivery action is blocked safely and no coordinates leave the test environment.
9. Coordinator records evidence, defects, and retest owners.

## 5. Pass/fail checklist

### Partner and access
- [ ] Doctor, pharmacy, and courier have each explicitly agreed.
- [ ] Each role uses a separate test account with least-privilege access.
- [ ] No production credentials or shared passwords are used.

### Appointment and doctor
- [ ] Patient can request an internal-medicine appointment using synthetic data.
- [ ] Availability and booking responses are consistent.
- [ ] Past appointment times are rejected.
- [ ] Doctor can access only authorized appointments.
- [ ] Doctor can issue a synthetic prescription and follow-up date.
- [ ] Patient address/GPS is not exposed to the doctor.

### Pharmacy
- [ ] Pharmacy can access only its authorized quote/order.
- [ ] Pharmacy can quote dummy items and prices.
- [ ] Missing items are represented correctly without exposing unrelated patient data.
- [ ] Patient approval is required before proceeding with the pharmacy split.

### Courier and delivery safety
- [ ] Courier can access only assigned synthetic tasks.
- [ ] Delivery cannot start without a valid private-router result.
- [ ] Missing router URL/token causes a clear fail-closed block.
- [ ] No patient coordinates are sent to a public routing service.
- [ ] Map distance is the billing basis; GPS is audit/review only, per product decision.
- [ ] No real cash collection or delivery occurs in this dry run.

### Evidence and release gate
- [ ] Record test timestamp, role, scenario, result, and sanitized evidence.
- [ ] Every failure has an owner and retest result.
- [ ] No unresolved critical/high security or privacy defect remains.
- [ ] No production rollout is implied by a successful dry run.

## 6. Go/no-go decision

**Current decision: NO-GO for live patient or medicine-delivery operations.** All three partners are still being recruited, and private routing is not available/configured.

A successful synthetic dry run may support a separately reviewed, limited appointment-only pilot only after the booking/doctor/privacy gates pass. Medicine delivery remains disabled until private routing, courier controls, pharmacy workflow, operational checks, and required approvals are verified.

## 7. Coordinator update template

Update this file or the pilot tracker only with status, not secrets:

- Doctor: searching / candidate identified / explicitly agreed / tested
- Pharmacy: searching / candidate identified / explicitly agreed / tested
- Courier: searching / candidate identified / explicitly agreed / tested
- Test window: not scheduled / proposed / confirmed
- Dry run: not started / passed / failed / retest required
- Delivery gate: blocked / private router verified in test / separately approved
