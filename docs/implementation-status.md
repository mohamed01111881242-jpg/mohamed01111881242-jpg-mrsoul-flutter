# Implementation status

This document distinguishes database objects from user-facing, tested workflows.

## Database work already recorded

- Core profile, clinic, doctor, appointment, pharmacy, prescription and order domains.
- Service areas and medical specialties; Al-Obour is the initial active area.
- Notification settings and in-app notifications.
- Appointment reminders and follow-up reminder scheduling.
- Delivery jobs, stops, courier events, delivery settings and courier accounting tables.
- Commission settings and audit/reporting objects; real collection remains disabled.
- Diagnostic centers, test catalog, diagnostic orders/items and diagnostic results.
- Private workflow attachment metadata and storage bucket/policies.

## Not yet confirmed complete

- Full patient, doctor, courier, pharmacy and diagnostic-center user interfaces.
- End-to-end booking, prescription, pharmacy split approval and delivery assignment.
- Live courier GPS tracking and proof-of-delivery upload from the UI.
- Diagnostic center order processing and patient result-release UI.
- Uploading documents/images from role screens.
- Real account-based tests for RLS and administrative RPCs.
- End-to-end testing of appointment and follow-up notifications in patient accounts.
- Complete restoration of the deployed frontend source into this repository.

## Operational constraints

- In-app notifications only; SMS, WhatsApp and push notifications are not established.
- No real payment collection, automatic deductions or transfers.
- Use synthetic test data only until legal, clinical, privacy and operational reviews are complete.
- Existing production deployments and Supabase configuration must be preserved.

## Patient doctor-availability selection prototype

- Added `prototype/patient/availability.html`, a standalone patient-facing demonstration for specialty, date and requested-time selection.
- The demo distinguishes: available at requested time, outside the doctor's working hours, requested slot already booked, doctor attendance not yet confirmed, and doctor-reported absence.
- It displays clinic address, working hours, consultation price, rating and a next alternative slot when sample data provides one.
- This is synthetic front-end data only. It is not connected to Supabase and does not create a real booking.
- Production availability must be calculated server-side from doctor weekly schedules, date-specific exceptions/holidays, appointment slot capacity and active bookings, plus the doctor's attendance confirmation for that session. A clinic being open must not imply every doctor is available.
