# Support message / ticket timestamp regression tests

These are required integration cases for the patch in
`support-message-ticket-touch-fix.sql`. Run only against an isolated local
Supabase database with synthetic auth users, profiles, tickets, and messages.
Do not use production patient/customer data.

## Required assertions

1. Requester inserts a normal message on their own ticket:
   - INSERT succeeds under the existing `support_messages_insert_allowed` policy.
   - The database overwrites any client-supplied `created_at` with its own
     per-row wall-clock timestamp.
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

9. Multi-row INSERT into `support_messages`:
   - Every inserted row receives a database-generated timestamp.
   - The timestamps are checked per row; do not assume one transaction-wide
     timestamp.
   - Each customer-visible message produces one `message_added` event.
   - The final ticket timestamp equals the latest inserted message timestamp.

10. Trigger-depth boundary:
    - A normal message INSERT reaches the ticket guard through the nested
      message AFTER trigger and is accepted through the narrow internal path.
    - A direct client UPDATE cannot satisfy the nested-trigger condition.
    - A message INSERT that fails RLS does not touch the ticket or create events.

11. Concurrent/out-of-order message inserts:
    - Use two independent database sessions and synthetic messages for the
      same ticket.
    - Arrange for the older message timestamp/update to complete after the
      newer message update where the harness permits deterministic control.
    - Assert `last_message_at` never moves backwards and remains equal to the
      greatest customer-visible message timestamp for that ticket.
    - A stale message touch must not create a `ticket_updated` event.

## Test setup notes

- Use distinct synthetic profiles for requester, authorized agent, restricted
  agent, unrelated user, and admin.
- Set request JWT claims through the supported Supabase test harness; do not
  emulate authorization by changing table ownership or disabling RLS.
- Run each negative case in a transaction and roll it back.
- Include repeated/matching timestamp values in synthetic test rows where
  feasible; verify the guard requires the nested trigger context and exact
  ticket, sender, customer-visible message predicates, not timestamp equality
  alone.
