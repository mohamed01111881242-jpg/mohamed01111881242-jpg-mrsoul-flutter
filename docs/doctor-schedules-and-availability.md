# Doctor schedules and patient availability

## Database objects applied to Supabase project `fsyfuscyctoblubatcxe`

- `doctor_weekly_schedules`: one weekly working-hours row per doctor/clinic/day, with opening/closing time and slot duration.
- `doctor_schedule_exceptions`: date-specific closure or modified hours; an exception overrides the weekly schedule for that date.
- `doctor_attendance_confirmations`: per doctor/clinic/day response: `pending`, `ready`, or `absent`.
- `search_doctor_availability(specialty_id, date, time)`: authenticated RPC returning the doctor, clinic, consultation price, hours, availability status, and next available slot.

## Patient-facing status values

- `available`: working hours include the requested time, the doctor confirmed readiness, and no pending/confirmed appointment occupies that slot.
- `closed`: no working schedule for that weekday, requested time outside working hours, or a date exception closes the clinic session.
- `booked`: a pending or confirmed appointment occupies the requested slot.
- `attendance_pending`: no readiness confirmation has been recorded yet. The slot must not be offered as confirmed.
- `absent`: the doctor reported absence for that date.

## Security

- RLS is enabled on all three new tables.
- Anonymous access is revoked. Authenticated users can read active clinic schedules/statuses.
- Schedule and attendance mutations are restricted by RLS to the linked doctor or active admin.
- The public RPC is SECURITY INVOKER. The internal helper lives in the non-exposed `private` schema and checks that an authenticated caller exists; it returns availability data only, not patient details.
- Supabase security advisor no longer reports the availability RPC as a public-schema SECURITY DEFINER warning.

## Important limitations / next integration work

- The patient availability page is connected to the directory and slot RPCs; it loads active doctor/clinic listings and date-specific slots from Supabase. It also collects case difficulty and displays clinic directions. This integration still needs real-account end-to-end verification.
- Existing doctor-clinic relationships and specialty assignments must be populated before real doctors appear.
- Weekly schedule rows, date exceptions, and daily attendance confirmations must be entered through a doctor/admin UI.
- The current RPC evaluates exact requested start times and pending/confirmed appointment occupancy. Before production, align the slot grid, consultation duration, buffers, timezone handling, and booking transaction/locking so simultaneous requests cannot double-book.
- The current availability RPC requires an authenticated session. A public guest-search endpoint is intentionally not exposed.
- No real patient booking or end-to-end doctor account test has been completed.
