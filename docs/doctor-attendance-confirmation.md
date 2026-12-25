# Doctor attendance confirmation workflow

## Goal
Reduce appointments disrupted by doctors who are listed as available but are absent on the day.

## Proposed workflow
1. Appointment slots remain provisional until the doctor confirms availability for the relevant session/day. A published schedule alone is not proof of attendance.
2. Before the first appointment of a session, the platform sends the doctor an in-app prompt with an audible alert. Suggested default: 60 minutes before the first appointment, configurable by the administrator.
3. Prompt text: "دكتور، لديك مواعيد اليوم. هل أنت موجود وجاهز لاستقبال المرضى؟"
4. Doctor must choose one explicit response:
   - "موجود وجاهز": record confirmation timestamp and confirm the session's appointments.
   - "غياب": record absence reason (optional/required by admin policy), mark affected appointments as needing rebooking, and immediately notify operations/admin.
5. If there is no response by the configured deadline, mark the session "لم يتم التأكيد" (not automatically present). Send a second reminder and escalate to admin/clinic operations.
6. For a reported absence or unanswered deadline, notify affected patients and offer rebooking with another available doctor or another time. Do not silently leave patients believing the booking is confirmed.
7. Keep an audit trail: doctor, session/date, prompt sent time, delivery/read status where available, response, response time, absence reason, and admin action.

## Important distinctions
- "موجود وجاهز" confirms availability; it is not proof that the doctor has physically arrived. Optionally add a second check-in at clinic arrival.
- A sound can only play when the browser/app has permission and is allowed to run; mobile operating systems may suppress background audio. Use push notifications where supported and an in-app audible alert while the app is open. Do not promise guaranteed sound while the app is closed.
- Avoid auto-cancelling patient appointments solely because a push notification failed. Escalate unanswered confirmations to clinic/admin staff.
- Patient-facing status should distinguish "بانتظار تأكيد حضور الطبيب", "الطبيب أكد الجاهزية", and "الطبيب أبلغ بالغياب".

## Suggested data model (not yet implemented)
- doctor_sessions: doctor_profile_id, clinic_id, session_date, starts_at, ends_at, status (pending/ready/absent/unconfirmed), confirmed_at, absence_reason, created_at, updated_at.
- doctor_readiness_prompts: session_id, channel, sent_at, delivered_at, read_at, response, responded_at, retry_count.
- appointment status or a linked session status should expose the confirmation state without overwriting the appointment's clinical lifecycle status.
- Add RLS so a doctor can read/respond only to their own sessions; clinic managers/admin can review sessions for their clinic/authorized scope; patients can read only the status relevant to their own appointments.

## Acceptance tests
- Ready response confirms the session and is visible to affected patients.
- Absence response alerts admin and marks linked appointments for patient outreach/rebooking.
- No response is escalated and never represented as confirmed attendance.
- Duplicate reminders do not create duplicate responses/events.
- Sound is tested on supported foreground devices; push/in-app fallback is tested separately.
- All status changes are auditable.

## Current implementation status
The admin prototype includes a visual mock-up of the doctor readiness page and a local demo tone. These controls are not connected to Supabase, do not send real notifications, and do not save doctor responses. Database tables, scheduling, push/in-app delivery, doctor-facing response UI, patient messaging, and end-to-end tests remain to be implemented.
