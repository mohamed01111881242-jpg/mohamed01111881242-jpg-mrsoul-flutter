# CI follow-up notification fix — 2026-12-27

- Run `52070013169` rebuilt all 58 replayable migrations and passed the partner-audit pgTAP test, but the synthetic doctor journey exposed a real mismatch: `enqueue_follow_up_notice()` emits `follow_up_scheduled` while `notifications_event_type_check` rejected that event. The failure occurred when the doctor issued a prescription with a follow-up date and correctly aborted the transaction.
- Added migration `20261227190000_allow_follow_up_scheduled_notification.sql` to preserve the existing allowlist and add the event emitted by the trigger.
- Updated local CI's exact migration count to 60 source files / 59 replayed files; the courier-ledger serialization migration remains excluded pending its separate concurrency test.
- The synthetic test remains rollback-only and uses synthetic identities and records. This repair has not been applied to hosted Supabase and PR #51 remains Draft/unmerged.
