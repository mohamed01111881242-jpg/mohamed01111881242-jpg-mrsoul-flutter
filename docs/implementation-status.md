# Implementation status

Last reviewed: 2026-12-25

This document distinguishes deployed UI, database logic, and workflows that have actually been tested with real role accounts. A database object or screen alone does not mean an end-to-end workflow is complete.

## Deployed web pages

- Patient availability and clinic directory: `/prototype/patient/availability.html`.
- Admin dashboard: `/prototype/admin/dashboard.html`.
- Doctor appointments and attendance: `/prototype/doctor/appointments.html`.
- Support portal: `/prototype/support/index.html`.

The patient availability page is connected to Supabase. It calls:
- `get_patient_doctor_directory` for active doctors, specialties, clinic address/location, and consultation price.
- `get_patient_doctor_slots` for date-specific availability and attendance-confirmed slots.
- `create_patient_appointment` to create a pending appointment after server-side validation.

The patient page displays clinic directions. If the patient grants browser geolocation permission, the coordinates are used locally to estimate distance and open directions; the booking request explicitly sends no patient address or location to the doctor.

The doctor page supports sign-in, viewing appointments, clinic location, confirming or declining attendance for a clinic session, and now exposes accept/decline actions for pending appointment requests. Those actions call the `doctor_respond_to_appointment` RPC, which verifies the active doctor, locks the appointment row, and permits only pending-to-confirmed or pending-to-cancelled transitions. The new response flow has passed an unauthenticated-access rejection check but still needs a real doctor-account end-to-end test. A complete prescription editor and follow-up entry are not yet available. The patient page does not yet collect case difficulty and displays a placeholder instead of live doctor ratings.

The admin dashboard includes clinic management, doctor invitation and activation, doctor-clinic links and consultation prices, weekly schedules, date exceptions, platform couriers, pharmacy couriers, service areas, and delivery settings. These screens still require account-based verification.

## Database and server-side logic

- Core profiles, clinics, specialties, service areas, appointments, prescriptions, pharmacies, pharmacy quotes/orders, delivery jobs/stops, courier accounting, notifications, support, and diagnostic tables exist.
- RLS is enabled on the public tables reviewed.
- Appointment creation validates an active patient, active doctor and clinic, enabled service area, doctor attendance confirmation, weekly schedule, date exception, slot alignment, and duplicate booking. It creates a pending appointment and notification.
- Doctor invitation uses the `admin-create-doctor` Edge Function. Version 2 keeps JWT verification enabled, verifies the caller is an active admin, sends an email invitation, creates an inactive doctor profile, and allows the optional phone field to remain blank.
- Four Edge Functions are active for admin creation of doctors, couriers, pharmacy couriers, and support agents.

## Current test-data state

At the last database check:
- One active admin profile exists.
- The test clinic "عيادة موعدك فارما التجريبية" exists in Al-Obour and remains inactive.
- No patient account/profile has been created for the configured patient email yet.
- No doctor account/profile has been created for the test doctor email yet.
- No doctor-clinic links, schedules, attendance confirmations, appointments, prescriptions, pharmacies, delivery jobs, or support agents are registered.

No real patient-to-doctor booking or prescription-to-delivery cycle has been completed end to end.

## Not yet confirmed complete

- Create and verify the test doctor through the admin invitation flow; link the doctor to the inactive test clinic; add a test specialty, schedule, and attendance confirmation.
- Test booking with a real patient account and doctor account, including slot conflicts, attendance absence, date exceptions, notifications, and doctor response.
- Patient case-difficulty capture and a real doctor-rating/review source.
- Patient appointment history, prescription creation/editing, and follow-up handling.
- Pharmacy onboarding and authenticated pharmacy screens/RPCs for quotes, item availability, missing-item forwarding, patient split approval, and order preparation.
- Courier assignment, multi-pharmacy pickup, route distance calculation, GPS audit, cash collection, proof of delivery, failure handling, and courier settlement.
- Support ticket lifecycle with real support-agent permissions and notifications.
- Full RLS/policy review and role-based tests for every exposed table and storage bucket.
- Verify all form actions and empty/error/loading states on mobile and desktop.
- Clinical, privacy, legal, and operational review before any real patient or pharmacy data is used.

## Operational constraints

- Use synthetic test data until clinical, legal, privacy, and operational reviews are complete.
- In-app notifications exist; SMS, WhatsApp, and push delivery are not established.
- No real payment collection, automatic deductions, or transfers are established.
- Map billing distance and GPS audit settings exist in the database, but a complete production delivery workflow has not been verified.
- Preserve existing production deployments and Supabase configuration. Never expose service-role secrets in browser code.
