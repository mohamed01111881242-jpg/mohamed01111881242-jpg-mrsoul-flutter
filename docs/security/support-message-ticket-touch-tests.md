# Support message / ticket timestamp regression tests

These are required integration cases for the patch in
`support-message-ticket-touch-fix.sql`. Run only against an isolated local
Supabase database with synthetic auth users, profiles, tickets, and messages.
Do not use production patient/customer data.

## Required assertions

1. Requester inserts a normal message on their own ticket:
   - INSERT succeeds under the existing `support_messages_insert_allowed` policy.
   - `support_tickets.last_message_at` equals that message's `created_at`.
   - Exactly one `message_added` event is recorded.
   - No extra `ticket_updated` event is recorded for the timestamp-only touch.

2. Authorized support agent inserts a normal reply on an accessible ticket:
   - INSERT succeeds only with `reply` permission.
   - Timestamp advances to the reply's `created_at`.
   - Message event is attributed to the sender.

3. Authorized support agent inserts an internal note:
   - INSERT succeeds only with `internal_notes` permission.
   - An `internal_note_added` event is recorded.
   - `last_message_at` does not change.
   - The requester cannot SELECT the internal note.

4. Support agent without `reply` permission attempts a normal reply:
   - INSERT is rejected by RLS.
   - Ticket timestamp and event count remain unchanged.

5. Authenticated user who cannot access the ticket attempts to insert a message:
   - INSERT is rejected by RLS.
   - Ticket timestamp and event count remain unchanged.

6. Authenticated user directly updates only `last_message_at`:
   - UPDATE is rejected by the ticket guard.
   - Ticket timestamp remains unchanged.

7. Authenticated user attempts to change status, priority, or assignee without
   the corresponding permission:
   - Each UPDATE is rejected.
   - No ticket event is written.

8. Admin updates a legitimate ticket field:
   - UPDATE succeeds.
   - Exactly one `ticket_updated` event is recorded with old/new values.

## Test setup notes

- Use distinct synthetic profiles for requester, authorized agent, restricted
  agent, unrelated user, and admin.
- Set request JWT claims through the supported Supabase test harness; do not
  emulate authorization by changing table ownership or disabling RLS.
- Run each negative case in a transaction and roll it back.
- Include a timestamp collision case (two messages sharing a timestamp) and
  verify the exact sender/ticket predicates still prevent an unrelated user
  from changing the ticket timestamp.
