# Production Migration History Reconciliation

Status: **BLOCKING — no production migration or deployment is authorized by this document.**

Checked read-only on 2026-12-25 against:
- Repository migration filenames on `main`.
- Supabase project's migration history via the read-only migration-list operation.

No migration was applied, repaired, renamed, deleted, or otherwise changed in the hosted database during this inspection.

## 1. Critical finding: the repository is not a complete, replayable migration history

The hosted database reports 25 migrations before the first migration currently present in this repository. The corresponding SQL files are not present under `supabase/migrations/`.

The missing hosted migration versions are:

| Hosted version | Hosted migration name |
|---|---|
| 20261216063838 | initial_mawedak_core_schema |
| 20261216064117 | admin_managed_platform_settings |
| 20261216064126 | secure_admin_settings_audit |
| 20261216064442 | lock_single_admin_account |
| 20261216064828 | remove_public_admin_claim_rpc |
| 20261216065016 | add_pharmacy_prescription_delivery_core |
| 20261216065026 | index_audit_and_delivery_settings_foreign_keys |
| 20261216100629 | enforce_delivery_financial_invariants_and_indexes |
| 20261216100639 | remove_redundant_duplicate_indexes |
| 20261216170316 | index_remaining_foreign_key_columns |
| 20261216170913 | activate_patient_profiles_on_signup |
| 20261224095032 | appointments_admin_read_active_and_participant_active |
| 20261224095613 | appointments_merge_select_policies |
| 20261224124348 | fixed_partner_commissions_and_review_only_ledger |
| 20261224124444 | commission_automation_audit_and_reporting |
| 20261224124551 | lock_down_commission_trigger_functions |
| 20261224125929 | add_private_workflow_attachments_for_all_roles |
| 20261224130125 | admin_managed_notifications_and_appointment_reminders |
| 20261224130144 | schedule_admin_configured_appointment_reminders |
| 20261224130157 | audit_notification_admin_settings |
| 20261224142259 | admin_operational_read_policies |
| 20261224145640 | admin_management_foundation |
| 20261224151035 | add_diagnostic_center_account_role |
| 20261224151052 | diagnostic_centers_and_lab_workflow |
| 20261225123255 | admin_broadcast_system_notifications |

Without these migrations (or a reviewed, data-free schema baseline that faithfully replaces them), a fresh local Supabase stack cannot reconstruct the production schema. Applying only the later feature migrations to a blank database is not a valid end-to-end test.

## 2. Critical finding: source filenames do not match hosted migration versions

The following source files exist, but the hosted migration history records the same-named migrations under different versions:

| Current repository file | Hosted version recorded |
|---|---:|
| `20261225134000_revoke_anon_public_grants.sql` | `20261225175753` |
| `20261225140000_active_role_sensitive_read_policies.sql` | `20261225175756` |
| `20261225143000_empty_search_path_server_functions.sql` | `20261225175758` |
| `20261225150000_partner_role_applications.sql` | `20261225173554` |
| `20261225190000_partner_admin_approval.sql` | `20261225173557` |
| `20261225200000_partner_decision_audit.sql` | `20261225173600` |
| `20261225210000_partner_facility_verification.sql` | `20261225173603` |
| `20261225220000_lock_approved_partner_assignments.sql` | `20261225173606` |
| `20261226090000_atomic_partner_provisioning.sql` | `20261225173610` |
| `20261226110000_restrict_delivery_settings_visibility.sql` | `20261225173509` |
| `20261225191000_fix_admin_dispatchable_order_sort.sql` | `20261225184516` |
| `20261225190000_optimize_role_applications_rls_initplans.sql` | `20261225185003` |

There is also a duplicate timestamp in the repository: both `20261225190000_partner_admin_approval.sql` and `20261225190000_optimize_role_applications_rls_initplans.sql` use version `20261225190000`. The hosted database has two distinct versions for these changes, as shown above. Duplicate migration versions must be resolved before using the repository as a clean local migration chain.

## 3. What is safe today

- The existing partner-onboarding GitHub Actions workflow is a deliberately limited PostgreSQL harness. It bootstraps only the objects needed for partner-onboarding tests and applies a selected migration subset.
- The passing run `51834599835` proves that limited partner-onboarding harness passed. It does not prove the full project schema can be reconstructed.
- The prototype validation run `51834599823` proves the checks in that workflow passed. It is not a full role-based product journey.
- Production currently has no synthetic patient, doctor, pharmacy, or courier accounts, and no appointment/prescription/order/delivery test records were created during this review.

## 4. Required safe reconciliation sequence

1. Obtain a **schema-only** export of the hosted project's application schemas and relevant Auth/Storage customizations. Do not export table data, auth users, storage objects, secrets, Vault contents, or production personal information.
2. Review the export for secrets, personal data, platform-managed objects, and destructive statements before committing anything.
3. Establish a single reviewed baseline migration for a fresh local Supabase stack, or restore the complete original migration chain if the original SQL files can be recovered. Do not combine both approaches.
4. Reconcile all migration filenames with the hosted migration history. Confirm file contents correspond to the exact hosted migration name/version before changing a filename. Do not run `migration repair`, `db push`, `db reset --remote`, or apply any migration against production as part of this task.
5. Pin a compatible Supabase CLI version in CI and explicitly target the local stack. Supabase CLI v3 now defaults database commands to local and requires explicit `--remote` for hosted targets; do not add hosted-target flags to this test workflow.
6. Run `supabase start` and `supabase db reset` only in the disposable GitHub Actions runner. Confirm all migrations apply from a clean database.
7. Only then add isolated Auth users, Storage test objects, Edge Function tests, private routing mock, four-role positive/negative journeys, and two-session concurrency tests.
8. Keep the full journey **BLOCKED** until each test has sanitized evidence. Production launch remains a separate approval and release process.

## 5. Release decision

**NOT READY for full end-to-end execution or official operation yet.**

The immediate blocker is not a missing paid service. It is source-of-truth drift: the repository lacks the original schema migrations and several migration versions differ from the hosted history. The safe next action is to recover and review a schema-only baseline, then reconcile the migration chain. No production database changes, account provisioning, Vercel deployment, SSO changes, paid resources, or real patient operations are authorized here.


---

## Superseding CI update — 2026-12-27

The inventory above describes the state of the default branch at the time of the 2026-12-25 read-only comparison. A later recovery/feature branch, `fix/web-push-public-key-bootstrap` (PR #52, still Draft), now contains a reproducible local migration replay workflow.

Verified from GitHub Actions for head `9996470c6736755cfdc44e2cac972ca59afb4f58`:
- The isolated Supabase job completed successfully.
- The job rebuilt a disposable database from 59 historical, reconciliation, and feature migrations and verified the local migration ledger.
- The rollback-only SQL regression job completed successfully, including the provider receivables and workflow checks in that branch.
- The separate courier private-router parser unit workflow completed successfully.
- The pending courier-ledger serialization migration is not considered production-approved by this CI result; a real two-independent-session concurrency test is still required.

This is a meaningful improvement: the recovered branch can reconstruct and test the schema in CI. It does **not** mean the recovery has been merged into `main`, that every hosted migration is applied to production, or that the full authenticated browser journey passed. PR #52 remains Draft and contains the owner's deferred Push work; do not merge it as a single bundle without separately reviewing and preserving that deferral.

### Updated interpretation
- The historical missing-file/version-drift finding remains accurate for the default branch snapshot used in the original comparison.
- The recovery branch has a passing isolated replay; the immediate source-chain task is now to review and promote the recovered migration chain to the default branch without silently applying it to production.
- Production still has 51 migration-history entries as of this checkpoint. No production migration repair, migration application, or account provisioning occurred as part of the CI run.
- Full product E2E remains blocked on isolated Auth/Storage/Edge Function browser actors, private synthetic routing, positive and negative role journeys, and device acceptance.

**Release decision remains unchanged:** no real patient intake, prescriptions, medicine fulfillment, or customer cash collection until all operational, clinical, privacy, and legal gates are independently satisfied.
