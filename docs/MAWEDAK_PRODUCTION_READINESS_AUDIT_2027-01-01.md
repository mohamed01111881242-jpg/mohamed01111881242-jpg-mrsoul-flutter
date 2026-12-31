# Mawaedak production-readiness audit (2027-01-01)

This is a read-only audit note. It does not change Supabase production, merge application code, create accounts, or deploy services.

## Verified snapshot

- Supabase project: `fsyfuscyctoblubatcxe`.
- Public-schema `SECURITY DEFINER` functions reviewed: 44 in the catalog snapshot.
- 28 of those functions grant EXECUTE to `authenticated`; none of those 28 grant EXECUTE to `PUBLIC` or `anon` in the inspected ACL snapshot.
- The 28 functions are a mixed set: admin RPCs, patient/doctor/pharmacy/courier RPCs. Their function bodies contain role/ownership checks in varying forms. This count alone is not a finding of 28 vulnerabilities.
- Trigger/internal routines (commission audit/ledger triggers, notification preference trigger, follow-up enqueue trigger) are not part of the authenticated-executable list inspected.
- `provision_approved_partner` and `courier_start_delivery_server` were inspected: both accept explicit profile IDs and perform profile/role/status/assignment checks in their bodies. Their callers and grants still need separate review.
- Production Vault lookup found no `mawedak_push_worker_secret`.
- Production Cron has `mawedak-appointment-reminders`; no `mawedak-send-web-push` job was found.
- No production changes were made during this audit.

## Open release blockers

1. Configure a push-worker secret through a secure operator-controlled channel; never commit it or paste it into source.
2. Add/verify the push-worker scheduled invocation only after the secret exists and endpoint authentication is tested.
3. Review every authenticated-executable SECURITY DEFINER function against a per-role authorization matrix and negative tests. Prioritize admin dispatch/financial RPCs, courier issue/report/completion RPCs, pharmacy quote RPCs, and patient split-approval RPC.
4. Confirm prescription object storage uses private buckets and per-object authorization; SQL row policies do not protect storage objects automatically.
5. Create isolated, non-production test identities for patient, doctor, pharmacy, courier, support, and admin. Run the full booking-to-delivery lifecycle and role-negative tests.
6. Verify cash collection/ledger reconciliation, map-distance billing versus GPS audit, and failed-delivery reassignment.
7. Test push delivery on a real Android device in foreground/background, including permission denial and token rotation.
8. Verify APK public distribution and web deployment URLs from a clean unauthenticated session.

## Important interpretation

Do not blanket-revoke EXECUTE from authenticated: the application uses authenticated RPCs for normal patient, doctor, pharmacy, and courier workflows. Changes must be narrow, tested, and shipped as reviewed migrations. Do not deploy pending migrations or secrets to production as part of a static audit.
