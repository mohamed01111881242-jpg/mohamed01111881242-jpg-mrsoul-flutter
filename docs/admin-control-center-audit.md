# Mawaedak Pharma — Admin Control Center Audit

Audit date: 2026-12-28
Target: `feat/admin-operations-dashboard` / PR #56
Environment inspected: production Supabase, read-only. No production writes were made.

## Verified platform inventory

- 51 public base tables; every public table has RLS enabled.
- 55 recorded production migrations; latest recorded version: `20261227133905`.
- 10 active Supabase Edge Functions were returned by the project API.
- One active admin profile exists.
- Current production sample counts: 2 clinics; 0 profiles for patient/doctor/pharmacy/courier/support roles; 0 appointments, prescriptions, pharmacy orders, diagnostic orders, support tickets, and commission ledger entries; 0 pharmacies.
- Empty operational lists are therefore consistent with the current production dataset. They must not be presented as proof that the corresponding features do not exist.
- The current operations dashboard is connected to real RPCs for dispatchable pharmacy orders, available couriers, failed deliveries, courier balances, dispatch, reassignment, and debt receipts.
- PR #56's latest workflow run passed both jobs: inline JavaScript/RPC contract validation and isolated replay of 55 historical/reconciliation migrations.
- Preview deployment is READY. Authenticated browser E2E is still not complete. PR #56 remains Draft and must not be merged as production-ready.

## Existing administrative write paths confirmed

| Capability | Existing backend | Audit / guard | Admin UI status |
|---|---|---|---|
| Activate/deactivate a profile | `admin_set_profile_active(profile_id,is_active)` | Active-admin check; prevents disabling admin; writes `admin_operations_audit` | Not wired into control UI |
| Activate/deactivate a clinic | `admin_set_clinic_active(clinic_id,is_active)` | Active-admin check; writes `admin_operations_audit` | Not wired into control UI |
| Hide/show doctor review | `admin_set_doctor_review_visibility(review_id,is_visible)` | Active-admin check | Not wired into control UI |
| Dispatch approved pharmacy order | `admin_dispatch_pharmacy_order(...)` | Active-admin check in RPC | Wired in operations page |
| Reassign eligible failed delivery | `admin_reassign_failed_delivery(...)` | Active-admin check; picked-up stops fail closed | Wired in operations page |
| Record courier debt payment | `admin_record_courier_debt_payment(...)` | Active-admin check and amount validation | Wired in operations page |
| Read courier accounts | `admin_get_courier_financials()` | Active-admin check | Wired in operations page |

## Control-center delivery matrix

| Module | Existing source | Safe actions already available | Missing work before calling it controlled |
|---|---|---|---|
| Global overview | Core tables and existing operational RPCs | Dispatch/failed delivery/courier financial summary | Unified read RPCs with clear scope, trends, source-health, date filters |
| Accounts and roles | `profiles`, `role_applications`, partner provisioning Edge Functions | Profile activation; partner provisioning workflow | Admin list/search/detail RPCs; audited role/application decisions; UI |
| Clinics and doctors | `clinics`, `doctor_clinics`, schedules, specialties, attendance | Clinic activation; review visibility | Doctor/clinic directory RPCs, doctor activation and schedule controls, attendance exception workflow |
| Pharmacies | `pharmacies`, quotes, pharmacy orders | Existing pharmacy quote/order workflows | Admin directory, verification/activation RPCs, service coverage and exception controls |
| Appointments and prescriptions | `appointments`, `prescriptions`, `prescription_items` | Patient/doctor workflows | Privacy-minimized admin search and status support tools; no routine exposure of clinical notes or prescription contents |
| Delivery | `delivery_jobs`, `delivery_stops`, events, GPS samples | Dispatch, reassignment, courier ledger | Queue-wide oversight, SLA/exception controls, secure location review |
| Finance | `delivery_settings`, `commission_settings`, ledgers and audit tables | Courier debt receipt; settings tables have admin RLS | Versioned settings RPCs, effective dates, immutable historical snapshots, partner receivables and settlement review |
| Service areas | `service_areas` and audit table | Admin ALL policy exists | Dedicated validation RPCs/UI, overlap checks and activation preview |
| Customer support | `support_tickets`, messages, events | Admin read/update policy | Admin inbox UI, assignment/close/escalation RPCs and event trail |
| Notifications | notification tables/settings and push Edge Functions | Existing device/push workflow | Delivery health, templates, retry and failure controls; protect secrets |
| Security and audit | `admin_operations_audit`, settings audit tables, RLS | Active-admin audit read policy | Unified audit viewer, export controls, session/security view, backup/restore runbook |

## Non-negotiable product rules

1. The platform does not collect customer money. Patients pay the doctor/clinic, pharmacy, or courier directly. The platform records its receivables from providers/couriers.
2. Delivery billing uses map distance; GPS is for audit/review. Customer cash collection remains direct with the courier.
3. Patient address/location is not shown to a doctor unless the patient explicitly shares it.
4. Do not expose patient GPS, clinical notes, or prescription contents in broad admin lists. Use purpose-limited detail access with an audit trail.
5. Financial setting changes must be effective-dated and must not rewrite historical transactions or delivery snapshots.
6. The single admin identity is protected; no second admin is to be created as part of this work.
7. Never use production patient records for UI or automated tests. Use synthetic accounts in a separate test environment.
8. Do not apply migrations, change production settings/secrets, or merge the PR until reviewed tests and authenticated E2E pass.

## Next implementation order

1. Build authenticated account/provider directory using the existing activation RPCs; add explicit confirmation and display audit outcome.
2. Build clinics/doctors and pharmacies management using narrow admin RPCs; do not write directly from the browser to sensitive tables.
3. Build bookings and prescription support views with masked/minimized data and audited break-glass detail access.
4. Build service-area and delivery/commission settings through versioned RPCs with effective dates and validation.
5. Build support, notifications, audit log and reporting modules.
6. Complete synthetic-account browser E2E for admin and non-admin roles, then review PR and deployment gates.

## Delivery status

This file is an evidence-based audit and implementation map, not a claim that the full admin console is complete. The existing operations page is a real but limited delivery-operations module. Full control remains in progress.
