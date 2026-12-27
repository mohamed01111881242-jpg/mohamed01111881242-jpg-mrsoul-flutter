# بوابات الجاهزية قبل تشغيل موعدك فارما

هذه القائمة تفصل بين وجود الكود وبين ثبوت التشغيل الآمن. لا تعتبر أي خانة مكتملة إلا بدليل اختبار محفوظ.

## A. مصدر التطبيق والنشر
- [ ] استعادة/تحديد مصدر الواجهة الكامل ومطابقته مع ما هو منشور.
- [ ] مراجعة كل الملفات والتبعيات وإعدادات البناء.
- [ ] إنشاء Preview معزول لا يغير Vercel Production أو إعدادات SSO.
- [ ] اختبار صفحات الهاتف والشاشات الكبيرة وحالات التحميل والخطأ والفراغ.
- [ ] تحديد خطة رجوع موثقة قبل أي نشر إنتاجي.
- [ ] موافقة المالك الصريحة قبل دمج أي PR أو نشر.

## B. الهوية والصلاحيات والخصوصية
- [ ] حسابات اختبار منفصلة: مريض، طبيب، صيدلية 1، صيدلية 2، مندوب، إدارة، دعم.
- [ ] اختبار السماح والرفض لكل دور على كل RPC وجدول وStorage bucket.
- [ ] التأكد أن الطبيب لا يرى عنوان المريض أو GPS الخاص به.
- [ ] التأكد أن الصيدلية لا ترى عنوان المريض أو بيانات طبية غير لازمة.
- [ ] التأكد أن المريض يرى عنوان العيادة وموقعها واتجاهات الوصول.
- [ ] اختبار تعطيل الحساب وإلغاء الجلسات والوصول بعد التعطيل.
- [ ] مراجعة سجلات التدقيق والاحتفاظ بالبيانات وحذفها.
- [ ] مراجعة قانونية وخصوصية مناسبة قبل استخدام بيانات صحية حقيقية.

## C. الحجز والعيادة
- [ ] التقاط صعوبة الحالة والتحقق من حفظها وعرضها فقط للأدوار المصرح لها.
- [ ] عرض التخصص والعيادة والطبيب والسعر والموقع بدقة.
- [ ] التحقق من توافر الطبيب وجدوله وتأكيد الحضور والاستثناءات.
- [ ] اختبار حجزين متزامنين لنفس الموعد ومنع الحجز المزدوج.
- [ ] اختبار قبول/رفض الطبيب للحجز.
- [ ] اختبار سجل المواعيد وحالة الكشف والإلغاء وإعادة الحجز.
- [ ] اختبار التقييمات ومنع التقييمات غير المصرح بها أو المكررة.
- [ ] اختبار الروشتة والأصناف والمتابعة وتعديلها وفق صلاحيات الطبيب.
- [ ] اختبار الإشعارات مع توضيح أن SMS/WhatsApp/Push غير مثبتة ما لم يتم تكاملها.

## D. الصيدليات
- [ ] إنشاء حسابات صيدليات حقيقية بموافقة أصحابها، بعد إكمال المراجعات.
- [ ] التحقق من نشاط الصيدلية ومنطقة الخدمة.
- [ ] اختبار عرض السعر والتوافر والكمية ومدة صلاحية العرض.
- [ ] اختبار إعادة توجيه الأصناف الناقصة فقط إلى الصيدلية التالية.
- [ ] اختبار منع تكرار الصنف أو تجاوز الكمية المطلوبة.
- [ ] اختبار موافقة المريض على تقسيم الأصناف والأسعار.
- [ ] اختبار رفض المريض أو انتهاء صلاحية العرض أو إلغاء الطلب.
- [ ] اختبار تأكيد تجهيز كل الصيدليات قبل إنشاء مهمة المندوب.

## E. التوصيل والمسارات
- [ ] توفير محرك مسارات خاص HTTPS معتمد ومفتاح سري محفوظ في الخادم فقط.
- [ ] اختبار route provider على بيانات اصطناعية داخل منطقة الإطلاق.
- [ ] عدم إرسال إحداثيات المرضى إلى OSRM demo أو أي خدمة عامة غير معتمدة.
- [ ] التحقق أن الخادم وحده يحسب مسافة الخريطة المستخدمة للفوترة.
- [ ] GPS للمراجعة فقط، مع توضيح دقة القياس وانقطاع الإشارة.
- [ ] اختبار ترتيب استلام الصيدليات ومحطات التسليم.
- [ ] اختبار فشل الاستلام بعد محطة سابقة، وتعطل الهاتف، وانقطاع الإنترنت.
- [ ] اختبار إثبات التسليم والتأكد من مسار التخزين الخاص والصلاحيات.
- [ ] اختبار التحصيل النقدي والتسوية والديون والحد الموحد للمندوب.
- [ ] اختبار إعادة الإسناد والتأخير والإلغاء والاسترجاع والشكاوى.

## F. الإدارة والدعم والعمليات
- [ ] مراجعة حساب الإدارة الوحيد وسياسة حماية الوصول.
- [ ] اختبار إعدادات رسوم التوصيل ونسبة المنصة وتاريخ سريان الإعدادات.
- [ ] اختبار أن تغيير الإعدادات لا يعدل الطلبات القديمة.
- [ ] اختبار ملخص الحسابات والتسوية ومطابقة السجلات.
- [ ] اختبار دورة تذكرة الدعم والصلاحيات والإشعارات.
- [ ] إعداد إجراءات تشغيل يومية ودليل تصعيد للحوادث.
- [ ] تعيين مسؤول دعم ووقت استجابة واقعي قبل البيع.

## G. الاختبار النهائي
- [ ] تشغيل رحلة اصطناعية كاملة: حجز → كشف → روشتة → عروض صيدليات → موافقة → تجهيز → توصيل → إثبات → تسوية.
- [ ] إعادة الرحلة مع حالات الفشل والرفض والتكرار والتزامن.
- [ ] حفظ نتائج الاختبارات ولقطات/سجلات خالية من بيانات شخصية.
- [ ] مراجعة مستقلة للخصوصية والأمان والعمليات.
- [ ] قبول العيادة التجريبية لنطاق التجربة كتابةً.
- [ ] خطة استجابة للحوادث والنسخ الاحتياطي والاستعادة.
- [ ] موافقة صريحة منفصلة على الترحيلات والنشر والإطلاق.

## حالة معروفة في 2026-12-25
- PR #2 مدمج، وثماني ترحيلات workflow مع ترحيل حارس إضافي طبقت سابقًا على المشروع الحي بموافقة سابقة.
- PRs #5–#11 غير مدمجة في وقت كتابة هذه الوثيقة.
- PR #5 يعالج استبدال OSRM العام بمحرك خاص، لكنه لا يثبت وجود محرك خاص أو token أو تكامل حي.
- لا يوجد اختبار End-to-End بحسابات أدوار حقيقية منفصلة.
- لا يوجد مسار تشغيل كامل مثبت مع عيادة وصيدليتين ومندوب.
- حماية كلمات المرور المسربة غير مفعلة على خطة Supabase الحالية؛ لا تتم ترقية الخطة أو دفع أي تكلفة دون موافقة جديدة.
- SSO في Vercel ما زال يقيّد الوصول؛ لا توصف صفحة الإنتاج بأنها عامة.
- هذه القائمة لا تعني أن كل العناصر غير مكتملة؛ يجب تحديث كل بند بالدليل عند اختباره.

## قرار الإطلاق
لا تبدأ تجربة مرضى حقيقية أو اشتراكًا مدفوعًا إلا بعد إغلاق البنود الحرجة في B وC وD وE وG، والحصول على الموافقات القانونية والتشغيلية اللازمة. يمكن إجراء عروض تعريفية ببيانات اصطناعية قبل ذلك.


---

## Current verified status update — 2026-12-25 18:05 UTC

The following live checks supersede the older status bullets above:
- Source restoration and the password-recovery/partner-onboarding synchronization are merged to `main` (PR #1 and PR #19). PR #17's partner onboarding and disposable PostgreSQL checks passed CI.
- Production Supabase is ACTIVE_HEALTHY. All 48 public tables have RLS enabled; direct anon table grants are zero; the private workflow-file bucket is not public.
- Partner application/provisioning migrations are already present in the live migration history. The preflight and provisioning Edge Functions are ACTIVE and their deployed source matches `main`. No applications or provisioning events exist yet, and only one admin profile exists.
- The seven server/trigger SECURITY DEFINER functions were pinned to an empty search_path and are not client-executable. The remaining 28 authenticated workflow SECURITY DEFINER functions still need negative role tests; do not revoke them wholesale.
- The courier-start Edge Function is deployed with a fail-closed private-router requirement. No private router configuration was verified, so real route calculation and delivery start are still blocked by design.
- The courier ledger serialization migration is source-only and has not been applied to production; a true two-session concurrency test is still required.
- The latest main Vercel Preview is READY but protected by SSO. The separate public demo remains simulation-only and uses synthetic values.
- Password reset code is merged, but Auth redirect URL and real reset-email delivery have not been verified.
- No patient, doctor, pharmacy, courier, or support accounts exist in the live profile table. No real end-to-end workflow has passed.

Do not change the unchecked end-to-end acceptance boxes to complete until a dated test record, build SHA, role, browser/device, and sanitized evidence are attached. Do not launch with real patient data or live medicine delivery while any critical B/C/D/E/G gate remains open.


---

## Verified handoff checkpoint — 2026-12-25 (supersedes stale unchecked source bullets)

### Completed and verified
- [x] Source restoration and the password-recovery/partner-onboarding implementation are synchronized to `main`; no open pull requests were found at the last repository audit.
- [x] An isolated Vercel Preview was built successfully from the synchronized application source. It remains SSO-protected; this is intentional and is not evidence of a public customer demo.
- [x] Supabase production project is healthy; all 48/48 public tables have RLS enabled and zero public tables retain direct anon SELECT/INSERT/UPDATE/DELETE grants.
- [x] Private workflow-file storage bucket is private with a restricted MIME allowlist and 10 MiB maximum object size.
- [x] Partner application, approval, audit, facility-verification, assignment-lock and atomic-provisioning migrations are present in the live migration history.
- [x] Partner preflight/provisioning functions are deployed and active with JWT verification. The courier-start function is active and fails closed without a valid private router.
- [x] The seven server/trigger SECURITY DEFINER functions have empty search_path and are not executable by anon/authenticated roles.
- [x] Partner onboarding disposable-PostgreSQL CI checks passed, including rollback fault injection for audit-trigger failure.

### Not complete — release blockers
- [ ] Create isolated synthetic accounts for patient, doctor, two pharmacies, courier and support; test the full workflow and all role-denial paths. Production currently has only the single admin profile and no role test accounts.
- [ ] Test the 28 authenticated SECURITY DEFINER workflow RPCs individually with wrong-role, inactive-role, unrelated-record and valid-role cases. Their empty search_path is verified, but advisor warnings remain until access behavior is proven.
- [ ] Run a genuine two-independent-session courier debt concurrency test; only then review and apply the source-only courier-ledger serialization migration.
- [ ] Provision an owner-controlled private HTTPS routing endpoint and server-side token; test it with synthetic coordinates. Until then, courier route start must remain blocked.
- [ ] Configure approved Supabase Auth redirect URLs and a real SMTP sender; test reset delivery, expired/reused links and non-enumerating responses.
- [ ] Run Android Chrome and desktop acceptance, including low-bandwidth, offline/retry, duplicate submission, session expiry and storage cross-role denial.
- [ ] Rehearse backup/restore, deployment rollback, incident response and manual fallback.
- [ ] Obtain independent legal, clinical, privacy and licensing review plus written pilot-clinic acceptance before any real patient or medicine-delivery operation.

### Owner decisions / inputs required (no paid changes made)
1. Private router: provide an already-owned always-on host/domain and permission to configure it, or explicitly approve a hosting/provider choice. Do not send patient coordinates to public demo routers.
2. Email: provide/choose an SMTP sender and authorize its use; secrets must be entered in Supabase Secrets by the owner, not committed to Git.
3. Preview access: explicitly approve any change to Vercel SSO. Current protection remains enabled.
4. Security setting: leaked-password protection is disabled on the current Supabase plan. Decide whether to keep the current plan/risk or approve a paid upgrade after seeing its price.
5. Pilot operations: nominate the clinic, two pharmacies, courier and support operator for a synthetic/staged pilot, then obtain their consent and documents before real onboarding.

**Release decision:** not production-ready for real patients, prescriptions, medicine fulfillment or cash collection. A synthetic demonstration is allowed; the separate public demo remains simulation-only. No production migration, paid upgrade, SSO change, real account provisioning or live delivery was performed as part of this checkpoint.


## Follow-up verification result — 2026-12-25

- A rollback-wrapped production SQL smoke test simulated the existing active admin identity under the authenticated role. Nineteen calls to doctor, patient, platform-courier, and pharmacy RPCs were rejected by their expected role guards. Four admin read RPCs and the admin-scoped support-contact path executed.
- The same test found that `admin_get_dispatchable_orders()` fails because it orders pharmacy quotes by `pharmacy_quotes.created_at`, which does not exist. The actual quote timestamp column is `submitted_at`.
- A corrected read-only query using `submitted_at NULLS LAST, pharmacy name, quote ID` compiled and returned zero eligible orders. The proposed function replacement and rollback-only regression check are in PR #25; the production function remains unchanged and broken until an approved migration is applied.
- All smoke-test calls were wrapped in a transaction and rolled back. No production records or schema were changed.
- This test does not prove successful patient, doctor, pharmacy, or courier journeys. Keep the dispatch workflow and full release gate open until the fix is reviewed/applied and all role journeys pass in an isolated test environment.


- A follow-up rollback-wrapped admin smoke test also exercised four mutation RPCs with non-existent synthetic IDs. Dispatch, failed-job reassignment, courier debt payment, and review-visibility changes each returned their expected validation errors; no data was changed. These checks validate negative paths only, not successful operations.


- A read-only scan of functions referencing `pharmacy_quotes` found a second invalid `q.created_at` reference in `pharmacy_get_my_accepted_orders()`. The actual column is `submitted_at`; a corrected query shape passed a read-only EXPLAIN. PR #25 now includes a fix for both affected RPCs. Both production functions remain unchanged until an approved migration is applied.


## Current gate status — 2026-12-25

### Newly completed
- [x] Merge PR #21–#25 into GitHub `main` (not the Vercel production branch).
- [x] Apply the two pharmacy quote timestamp RPC fixes to Supabase production (migration history version `20261225184516`); admin dispatch smoke test passed, with zero eligible live orders.
- [x] Apply the three `role_applications` RLS init-plan optimizations (migration history version `20261225185003`); rollback-only admin-positive and non-admin-negative checks passed with no retained test data.
- [x] Run the private-router Deno unit workflow: 4 passed, 0 failed.
- [x] Compile the courier-ledger serialization migration and pass its static lock-order/privilege assertions in a rollback transaction.

### Still blocked — do not mark complete
- [ ] Real two-independent-session courier debt/reservation concurrency test; the serialization migration remains unapplied.
- [ ] Private owner-controlled HTTPS routing service and server-side token; courier start must remain fail-closed.
- [ ] Synthetic patient, doctor, pharmacy, courier, and support accounts plus positive/negative role journeys and full booking-to-settlement E2E.
- [ ] Positive pharmacy accepted-orders test and real clinic/doctor availability/booking test.
- [ ] Auth redirect URL, SMTP sender, and password-reset delivery/reuse/expiry tests.
- [ ] Android Chrome/desktop QA, low-bandwidth/retry/session-expiry checks, storage cross-role checks, backup/restore and rollback drill.
- [ ] Independent clinical, legal, privacy, licensing and pilot-clinic approval.

**Release decision remains NOT READY for real patient data, prescriptions, medicine fulfillment or cash collection.** The public demo is simulation-only. No paid service, new Vercel production deployment, SSO change or real-role account provisioning was performed.


## Synthetic four-role journey preparation — 2026-12-25

- [x] Add `docs/synthetic-four-role-test-runbook.md` with isolated synthetic actors (patient, doctor, two pharmacies, courier, admin, support), the full booking → visit → prescription/follow-up → pharmacy split → patient approval → courier pickup/delivery → cash-simulation/ledger journey, negative role cases, concurrency cases, evidence requirements, and cleanup.
- [x] Confirm partner-onboarding disposable PostgreSQL workflow run [51834599835](https://github.com/mohamed01111881242-jpg/mohamed01111881242-jpg-mrsoul-flutter/actions/runs/51834599835) completed successfully: both static validation and PostgreSQL integration jobs passed, including migration application, catalog assertions, audit rollback fault injection, doctor/pharmacy/diagnostic-center provisioning, existing-patient rejection, courier review/assignment guards, audit RLS, and normalized license uniqueness.
- [x] Confirm prototype validation workflow run [51834599823](https://github.com/mohamed01111881242-jpg/mohamed01111881242-jpg-mrsoul-flutter/actions/runs/51834599823) passed Deno type-check, private-router unit tests, and inline JavaScript syntax checks.
- [ ] Execute the complete four-role journey in a disposable environment that includes Auth, Storage, Edge Functions, the full application schema, and a deterministic private routing mock. The current partner PostgreSQL harness tests onboarding only and is not a full Supabase runtime.
- [ ] Execute the 28 authenticated workflow RPC role matrix and genuine two-independent-session courier ledger concurrency test.
- [ ] Run Android/desktop UI acceptance and preserve sanitized evidence.

**Important:** the runbook is prepared, not executed. Passing partner-onboarding CI does not prove the complete patient-to-courier journey and does not authorize production launch. No production account, patient data, migration, deployment, secret, SSO setting, or paid resource was changed for this preparation.


## Migration source-of-truth blocker — 2026-12-25

- [ ] Recover/review the 25 hosted schema migrations missing from the repository or create one reviewed, data-free baseline.
- [ ] Reconcile 12 source migration filenames with the versions recorded in hosted migration history.
- [ ] Resolve the duplicate `20261225190000` migration version in the repository.
- [ ] Prove a clean local Supabase stack can replay the full schema before running role-based end-to-end tests.

See [production migration history reconciliation](production-migration-history-reconciliation.md) for the read-only inventory and safe recovery sequence.

**Release status:** full Supabase E2E remains BLOCKED until the source migration chain can reconstruct the application schema from an empty local environment. Do not use production as a test environment.


---

## Admin settings verification — 2026-12-27

### Verified from the current preview source and hosted schema (read-only inspection)
- The admin overview at `prototype/admin/index.html` is a demonstration dashboard: its counters, charts, recent appointments, and sample operational queues are hard-coded synthetic examples. It correctly labels itself as a demo and states that it does not perform real bookings or cash collection.
- The actual settings page at `prototype/admin/settings.html` authenticates the active admin profile and reads the singleton rows from `delivery_settings`, `commission_settings`, and `notification_settings`. It is explicitly read-only; it does not issue UPDATE/INSERT/DELETE requests.
- Hosted RLS inspection confirmed `delivery_settings` is restricted to `private.is_active_admin()`. `commission_settings` and `notification_settings` also have active-admin policies. The commission UPDATE policy additionally requires `collection_enabled = false`; do not expose a UI control that can enable collection until payment and settlement acceptance tests pass.
- Audit triggers exist for delivery, commission, and notification settings. The settings page reads the corresponding audit tables; audit history is not a substitute for testing a settings change end-to-end.

### Remaining admin-settings gates
- [ ] Build an editable settings workflow only against an isolated non-production database first; do not connect preview write controls to the hosted production project.
- [ ] Validate numeric bounds and invariants server-side: delivery fee non-negative, courier/platform shares sum to 100, debt limit non-negative, maximum fee not below minimum fee, billing distance source remains map, and GPS remains audit-only.
- [ ] Verify every accepted update writes the correct audit record with the authenticated admin identity and that rejected/unauthorized updates leave both settings and audit history unchanged.
- [ ] Keep commission collection disabled until cash/electronic collection, refunds, reconciliation, and accounting acceptance tests are complete.
- [ ] Replace demo counters and sample queues with explicitly sourced live queries only after role-scoped data access and privacy tests pass; otherwise keep the demo label prominent.

**Safety boundary:** this checkpoint used read-only schema/policy inspection. No hosted settings, accounts, payment flags, production migrations, or deployments were changed.


### SECURITY DEFINER inventory — read-only inspection, 2026-12-27
- The current hosted security check still reports 28 public `SECURITY DEFINER` functions executable by `authenticated` users.
- A read-only catalog inventory confirmed all 28 have an empty function-level `search_path` (`search_path=""`). This is a useful hardening property, but it does not prove authorization correctness or remove the advisor warning.
- The inventory showed 8 admin-oriented functions reference `private.is_active_admin()`; the remaining patient, doctor, pharmacy, and courier functions reference `auth.uid()` and role-related logic in their definitions. This is only a source-level triage signal, not a successful authorization test.
- Do not revoke EXECUTE wholesale: these functions include legitimate role workflows. Each must be tested with valid owner, wrong role, inactive account, unrelated record, and unauthenticated contexts before changing grants or function bodies.
- Leaked-password protection remains disabled in hosted Auth and requires a separate owner/plan decision; it was not changed during this audit.



### Partner application review audit — implementation in PR, 2026-12-27
- Added migration `20261227153000_role_application_review_audit.sql` to create an append-only review audit table and an `AFTER UPDATE` trigger for status, courier type, assigned pharmacy, and admin-note changes.
- The audit stores only changed field names and non-contact operational values. It deliberately does not copy applicant name, phone, email, or free-text admin-note contents.
- Authenticated clients receive SELECT only; RLS limits reads to active admins. Client INSERT/UPDATE/DELETE and direct EXECUTE on the trigger function are revoked.
- The partner applications page now displays the audit trail when the migration is present and degrades with a clear message while the migration is pending. No applicant records are modified by this UI change.
- Added ten targeted pgTAP assertions for table RLS, active-admin read policy, client table/sequence grants, trigger wiring, function execution rights, and PII exclusion. The workflow runs only this targeted pgTAP file because the legacy SQL test folder contains unrelated schema/RLS failures. CI's inline JS and courier route checks passed. The first broad pgTAP invocation exposed unrelated legacy SQL test failures and an audit-sequence grant; the sequence grant was revoked, and the workflow now isolates the targeted audit test. Corrected isolated replay and pgTAP validation must pass before this change is accepted.
- This migration has not been applied to the hosted production database.


## Free local role-regression CI — 2026-12-27

- Added a CI step to execute four rollback-only SQL regression files against the disposable local Supabase database created by GitHub Actions:
  - `doctor_prescriptions.sql`
  - `pharmacy_quote_workflow.sql`
  - `courier_dispatch.sql`
  - `active_role_sensitive_read_policies.sql`
- These checks exercise unauthenticated/wrong-role rejection and verify selected table/function grants and role-scoped read policies. They do not create retained records.
- `appointments_privacy.sql` is intentionally excluded because its doctor projection references clinic address columns that do not exist in the current reconstructed schema; this known mismatch must be fixed separately before that test is enabled.
- No hosted Supabase branch was created. The project currently has no development branches; the branch cost quote is USD 0.01344 per hour. To preserve the zero-cost preference, this test path uses the local Supabase stack on the repository's standard GitHub Actions runner instead.
- This remains negative-path and policy regression coverage. It does not create synthetic Auth users or prove positive booking, prescription persistence, multi-pharmacy split, courier pickup, cash settlement, or background push delivery.


### CI-discovered courier schema defect — 2026-12-27
- The first execution of the role SQL regression batch exposed a real migration-chain gap: courier dispatch and atomic partner provisioning reference `profiles.courier_kind`, but the reconstructed profile schema did not define that column.
- Added source migration `20261227170000_add_profile_courier_kind.sql`: non-null text column defaulting to `platform`, constrained to `platform|pharmacy`, plus a partial index for active couriers by operating model and area.
- Added an explicit schema assertion before the courier authorization tests so this dependency cannot silently regress.
- Follow-up CI run `52068461912` passed the full isolated replay, all 10 partner-audit pgTAP assertions, all five role/workflow SQL regression files, local migration-ledger verification, and clean local-stack shutdown. This confirms the courier schema fix is included in the tested migration chain; it does not constitute hosted production migration.
- The local Supabase CLI prints development-only local credentials during startup. Workflow output is now redirected to the runner's temporary directory and suppressed on success; production secrets were not used or rotated by this test.


### SECURITY DEFINER RPC source review — 2026-12-27
- Verified CI run `52068461912` completed successfully. Its rollback-only contract test enumerated 24 authenticated `public.SECURITY DEFINER` RPCs and confirmed empty function-level search paths, no `anon/PUBLIC` execute privilege, and a visible caller-identity/admin guard marker.
- Manually inspected the relevant migration definitions for the 24 enumerated RPCs. The appointment, prescription, pharmacy-quote, courier lifecycle, and patient review/history functions bind access to `auth.uid()` and the expected active role; admin dispatch, courier assignment, financial summaries, debt collection, and failure reassignment use `private.is_active_admin()`.
- Courier lifecycle functions additionally scope job/stop updates to the authenticated courier profile assigned to that job; pharmacy quote functions scope quote reads/writes to the authenticated pharmacy profile and its verified active facility; patient delivery and split-approval functions scope orders to the authenticated patient profile.
- This source review is a targeted first-pass, not a substitute for runtime positive/negative tests. The automated contract's visible-text marker can be satisfied without proving every branch or query is correct.
- Remaining high-priority gap: build disposable synthetic Auth actors for patient, doctor, pharmacy, courier, and unrelated users; prove allowed owner reads/writes and denied cross-account, wrong-role, inactive-account, and unassigned-job access. Then run a synthetic booking → prescription → pharmacy split → courier pickup → cash settlement journey entirely on the local CI database.
- No hosted Supabase project, production data, production secrets, or deployment settings were changed. PR #51 remains Draft and unmerged.


### Synthetic role positive-path regression — 2026-12-27
- Added `supabase/tests/synthetic_role_journey.sql` to the isolated local Supabase CI batch. It creates six synthetic non-admin Auth identities (two patients, two doctors, one pharmacy, one courier) and matching active profiles, plus a synthetic clinic and appointment. Every fixture is enclosed in a transaction and rolled back. The designated-admin guard intentionally prevents fabricating an admin profile, so admin-positive behavior remains covered only by the separate controlled admin checks, not by this fixture.
- The test verifies patient self-profile visibility and patient appointment-history access; the assigned doctor can issue and persist a prescription; an unrelated doctor cannot issue against that appointment; pharmacy and courier accounts pass their own role entry points and are rejected by the other role's entry point; 
- This is an initial runtime role-identity and positive/negative authorization slice. It does not yet exercise the full pharmacy missing-item forwarding, patient split approval, courier dispatch, GPS proof, storage-backed delivery proof, or cash settlement journey. Those require a second fixture layer and additional integration checks.
- The CI workflow now executes this SQL file against its disposable local Supabase database. No hosted users, real patient data, or production database are used.


- Follow-up CI run `52069149757` exposed the designated-admin-only profile guard when the synthetic test attempted to create a fake admin. The test was corrected to use six non-admin actors rather than weakening the guard; rerun pending for commit `eb977383fc75ecbc9b43fd743172ef4c22487eb0`.


### CI-discovered recursive profiles RLS defect — 2026-12-27
- The synthetic patient profile visibility assertion exposed a real policy defect: `profiles_admin_read_all` queried `public.profiles` from a SELECT policy on that same table, causing PostgreSQL's `infinite recursion detected in policy for relation "profiles"`.
- Added `20261227180000_fix_profiles_admin_read_recursion.sql`, replacing the self-referential policy predicate with the existing SECURITY DEFINER helper `private.is_active_admin()`. The helper checks the designated active admin identity without evaluating the profiles RLS policy recursively.
- Updated the isolated migration replay's exact source count from 58 to 59 and replay count from 57 to 58 (the separate courier-ledger migration remains held aside).
- This fix is limited to the PR branch and local CI replay; it has not been applied to hosted Supabase. The synthetic role suite must pass on the next run before this repair is considered validated.
