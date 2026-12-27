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

## Live acceptance checkpoint — 2026-12-27 (read-only production verification)

This section records the latest live checks and supersedes older counts where they differ. No production schema, account, secret, Vercel SSO setting, or deployment target was changed during this checkpoint.

### Verified
- Supabase project `fsyfuscyctoblubatcxe` reports `ACTIVE_HEALTHY`.
- The live `public` schema currently has 51 base tables; all 51 have RLS enabled.
- The appointment reminder cron is active and had 1,440 successful executions in the preceding 24-hour check.
- Live migration history currently contains 51 entries through `20261227133905`.
- `commission_ledger` exists. The proposed `partner_commission_receipts` table from the current feature branch migration is not yet present in production; the feature branch also contains `partner_get_my_commission_account()` and admin approval/receipt RPCs, but they remain unmerged/unapplied.
- The live profiles table contains exactly one profile, role `admin`; no patient, doctor, pharmacy, courier, diagnostic-center, or support test accounts are present.
- The courier-start Edge Function remains fail-closed when private routing URL/token are absent. No real delivery route can be started through that path until the owner-controlled HTTPS router is configured and tested.
- The latest Vercel preview built from commit `9996470c6736755cfdc44e2cac972ca59afb4f58` is READY. The public entry page and patient, doctor, pharmacy, courier, admin-preview, and partner-application paths returned successfully. The admin page explicitly identifies its values/actions as simulation-only.
- The latest PR #52 GitHub Actions checks inspected for head `9996470c6736755cfdc44e2cac972ca59afb4f58` passed Deno type-check, private-router parser tests, inline JavaScript checks, notification/security/regression contracts, isolated Supabase replay of 59 migrations, and rollback-only SQL regressions. A separate Edge Function unit workflow also passed. These are not a complete authenticated browser E2E run.

### Still open — do not mark complete
- [x] The PR #52 recovery branch now replays 59 historical, reconciliation, and feature migrations on an isolated Supabase stack; the latest migration-replay job and rollback-only SQL regression job passed. This supersedes the earlier statement that no full local replay was possible on the recovery branch.
- [ ] Promote/reconcile that recovered migration source into `main` after review, and compare the 59-source-migration replay set against the current 51-entry hosted migration ledger. The pending courier-ledger serialization migration remains a separately reviewed change; do not infer that a local replay authorizes a hosted migration.
- [ ] Preserve a clean, data-free migration chain on the default branch and rerun the full local replay there. No production migration repair, `db push`, or schema rewrite is authorized as a shortcut.
- [ ] Create a disposable local Supabase test stack that includes Auth, Storage, Edge Functions, the complete schema, and a deterministic synthetic routing adapter; then execute the documented multi-role workflow.
- [ ] Test the 28 authenticated-executable SECURITY DEFINER workflow RPCs with valid owner, wrong role, inactive role, unrelated record, and anonymous contexts. Their fixed empty search_path and lack of anon EXECUTE were verified, but successful and denied role behavior is not fully evidenced for every RPC.
- [ ] Run the genuine two-independent-session courier debt/ledger concurrency test before considering the source-only serialization migration.
- [ ] Configure and test an owner-controlled private HTTPS router; keep delivery start blocked until then.
- [ ] Verify Auth redirect URLs and real password-reset email delivery. Leaked-password protection remains disabled on the current plan.
- [ ] The weekly settlement reminder function is not installed in production, and no weekly settlement cron is active. Do not enable it until its migration is reviewed and notification prerequisites are independently accepted.
- [ ] Reconcile partner commission accounting: `commission_ledger` exists, but the queried partner receivable account table does not. Confirm the actual intended accounting model before creating schema.
- [ ] Review 31 unindexed foreign-key findings and 26 multiple-permissive-policy performance findings; index and policy changes must be justified and tested, not applied wholesale.
- [ ] Two RLS-enabled tables (`delivery_gps_samples` and `notification_push_deliveries`) have no direct policies and are intended for restricted RPC/server access; verify all access paths before changing this design.
- [ ] Re-run Android Chrome/desktop acceptance, backup/restore, rollback, incident response, and written pilot/legal/clinical/privacy approvals.

### Deferred by owner
- Web Push/VAPID repair remains deferred. The live config endpoint was previously observed returning 503 because the public VAPID key is missing or invalid. Do not reopen or claim this complete until the owner configures the secrets and an end-to-end push test passes.

### Release decision
**Preview/demo READY; production operation NOT READY.** Do not accept real patient data, issue live prescriptions, fulfill medicines, or collect cash through the platform until the critical role, migration, routing, workflow, and clinical/privacy/operational gates above have passed with sanitized evidence. No paid service, production migration, production deployment, SSO change, or real-role account provisioning was performed in this checkpoint.
