# خطة اختبار التزامن لمديونية المندوب — موعدك فارما

## الهدف

التحقق من أن قفل صف `profiles` المشترك يمنع تجاوز حد المديونية عند تداخل العمليات الفعلية. هذا الاختبار منفصل عن اختبارات static SQL وإعادة تشغيل migrations.

## حدود السلامة

- التشغيل على Supabase محلي/قاعدة PostgreSQL مؤقتة فقط.
- يمنع استخدام مشروع الإنتاج `fsyfuscyctoblubatcxe` أو أي بيانات مرضى/مندوبين حقيقية.
- كل بيانات الاختبار اصطناعية، مع courier profile ومهمات وصيدليات وطلبات مخصصة للاختبار.
- لا ترفع مفاتيح أو كلمات مرور أو JWTs إلى GitHub أو ملفات السجل.
- لا تطبق migration على الإنتاج ضمن هذا الاختبار.

## شروط الإعداد قبل التشغيل

1. تشغيل كل migrations على قاعدة محلية فارغة، بما فيها `20261226130000_courier_ledger_serialization.sql`.
2. إنشاء مستخدم auth تجريبي بدور courier، وprofile نشط من نوع platform.
3. إنشاء مستخدم admin تجريبي نشط لاختبار تحصيل الدين.
4. إنشاء طلبين/ثلاثة طلبات وصيدليات ومحطات توصيل اصطناعية، وكل مهمة assigned لنفس المندوب.
5. تثبيت إعدادات snapshot صريحة: رسوم/كم، نسب التقسيم مجموعها 100، وحد مديونية صغير يجعل السباق قابلًا للرصد.
6. تجهيز إثبات تسليم مملوك للمستخدم التجريبي، ومحطاته مستلمة، وعينتين GPS إذا كان تدقيق GPS مفعّلًا.
7. فتح جلستين PostgreSQL مستقلتين على الأقل، مع حاجز بدء (barrier) كي تتداخل المعاملات بدل تنفيذها بالتتابع.

## مصفوفة السيناريوهات

### A — بدء مهمتين في وقت واحد

- اجعل الدين المسجل + الحجوزات الحالية أقل من الحد بمقدار أقل من مجموع حصتي المنصة للمهمتين.
- نفّذ `courier_start_delivery_server` للمهمة الأولى والثانية بالتزامن في جلستين.
- المتوقع: تنجح عملية واحدة بحد أقصى، وترفض الأخرى عند إعادة قراءة الدين والحجوزات بعد الحصول على قفل المندوب.
- تحقق: لا تتجاوز `ledger debt + platform shares for in_progress jobs` الحد الموحد.

### B — بدء مهمة بالتزامن مع تحصيل دين

- اجعل تحصيل الدين وبدء المهمة يتنافسان على نفس profile lock.
- المتوقع: تسلسل واضح حسب من يحصل على القفل أولًا؛ لا تحصيل أكبر من الدين الفعلي، ولا بدء يتجاوز الحد بعد احتساب الحجز.
- تحقق من عدم وجود دفعة سالبة أو مكررة ومن صحة الرصيد النهائي.

### C — بدء مهمة بالتزامن مع إنهاء مهمة

- ابدأ مهمة ثانية بالتزامن مع `courier_complete_delivery` لمهمة أولى in_progress.
- المتوقع: نفس ترتيب القفل؛ عند اكتمال التسليم يتحول الحجز إلى قيد ledger داخل المعاملة نفسها، ولا توجد نافذة زمنية تسمح بتجاوز الحد.
- تحقق من الحالة النهائية لكل مهمة ومن وجود قيد platform_fee واحد فقط لكل تسليم ناجح.

## شروط النجاح

- لا يتجاوز الدين المسجل زائد حجوزات مهام in_progress الحد الموحد في أي نتيجة ملتزمة.
- لا توجد دفعات مكررة أو أرصدة سالبة غير مبررة.
- كل عملية مرفوضة تترك المهمة والـledger دون تغييرات جزئية.
- لا توجد deadlocks متكررة؛ وترتيب القفل ثابت profile ثم job.
- إعادة تشغيل الاختبارات عدة مرات تعطي نتائج متسقة.

## ما لم يُنفذ بعد

هذه وثيقة تشغيل وقبول وليست نتيجة اختبار. لم يتم بعد إنشاء fixtures أو تشغيل جلستين متزامنتين على الدوال الحقيقية. لا يجوز اعتبار PR #44 جاهزًا للدمج أو نشر migration قبل تنفيذ السيناريوهات الثلاثة وتسجيل مخرجاتها.


## Fixture dependency map verified against migrations

The first start/start scenario can avoid the prescription and pharmacy quote creation workflow by inserting synthetic rows directly into the isolated database, but it must preserve the real foreign-key and runtime requirements:

- `auth.users`: one synthetic auth user for the courier; `public.profiles`: active profile linked by `user_id`, role `courier`, `courier_kind='platform'`, area matching the order.
- `public.profiles` patient + `auth.users`: synthetic patient profile; `public.appointments`: valid patient, doctor, clinic references; `public.prescriptions`: issued prescription referencing that appointment and patient/doctor; `public.prescription_items`: at least one item.
- `public.pharmacy_orders`: one unique order per delivery job, referencing the prescription and patient; for the start RPC itself the job must already be assigned. Include delivery address/area/coordinates and an approved state if created through the real dispatch RPC.
- `public.pharmacies`: synthetic active, verified pharmacy with latitude/longitude; `public.delivery_stops`: at least one stop per job with non-null coordinates (the start RPC rejects missing stop coordinates).
- `public.delivery_jobs`: two distinct jobs assigned to the same courier, status `assigned`, valid fee/share columns, and a complete `settings_snapshot` JSON containing `price_per_km_piasters`, `courier_share_percent`, `platform_share_percent`, `minimum_delivery_fee_piasters`, `maximum_delivery_fee_piasters`, `courier_debt_limit_piasters`, and `gps_audit_enabled`.
- `public.delivery_settings` / `public.service_areas`: only needed when exercising the admin dispatch RPC rather than inserting assigned fixtures directly. The dispatch RPC validates active service area, approved patient order, accepted pharmacy quote, pharmacy verification/location, active platform courier and copies the settings into each job snapshot.
- `public.notifications`: the admin dispatch RPC inserts a courier notification; direct fixture insertion avoids relying on notification side effects in the focused start/start test.

## Focused start/start expected arithmetic

Use two jobs with equal calculated platform shares. Set the courier's existing ledger debt to zero and the debt limit to a value greater than one platform share but lower than the sum of both platform shares. Run the two calls simultaneously through separate database sessions. Exactly one should commit; the other should raise the debt-limit exception after waiting for the profile lock and observing the first job's in-progress reservation. Assert one job is `in_progress`, the other remains `assigned`, and the reserved sum equals exactly one platform share.

This focused fixture does not validate the dispatch workflow. The start/start concurrency test must still call the real `courier_start_delivery_server` function; do not replace its logic with a test-only implementation.


## Fixture implementation status (2026-12-26)

Added `supabase/tests/fixtures/courier_start_start_fixture.sql` on this branch. It creates only synthetic Auth identities and related patient, doctor, courier, clinic, appointment, issued-prescription, order, job, and coordinate-bearing stop rows with fixed test UUIDs. The two jobs share one active platform courier. Each 1 km start calculates a 1,000-piaster fee and a 150-piaster platform share; the 200-piaster limit permits one reservation but not two.

**Not yet executed.** The fixture has not been replayed against the local Supabase stack, and no two-session concurrency harness is wired into CI yet. In particular, the next validation must confirm the full migration-created columns and triggers accept the fixture, then run the actual `courier_start_delivery_server` RPC from two independent database connections and assert exactly one committed start. Do not interpret fixture creation or static replay as a concurrency result.

## Schema compatibility review (2026-12-26) — blocker confirmed

The fixture must **not** be wired into CI yet. Reviewing the complete recorded migration set on this branch found a schema/function mismatch that a successful migration replay does not detect:

- The base definition of `public.delivery_jobs` in `20261216065016_add_pharmacy_prescription_delivery_core.sql` does not define `billing_distance_source` or `settings_snapshot`.
- The delivery-job runtime-column reconciliation `20261225021045_restore_delivery_job_runtime_columns.sql` adds pickup/GPS/proof/recipient/failure fields only; it does not add either of those two columns.
- `20261225021050_courier_dispatch_and_cash_delivery.sql` inserts into both columns when dispatching a job, and both `courier_start_delivery_server` and the older route RPC read `settings_snapshot`.
- The fixture also inserts both columns. Therefore it will fail against the schema produced by the recorded migration replay unless an additional, explicitly reviewed schema reconciliation migration supplies them. The successful replay/static SQL checks do not prove those PL/pgSQL paths can execute.
- `profiles.courier_kind` is supplied by the partner-approval migration; it is not the missing field in this review.

**Required next action:** reconcile the missing `delivery_jobs` columns against the authoritative intended/hosted schema (including exact types, defaults, constraints, and any backfill requirements) before editing the fixture or writing a new migration. Do not guess a JSONB/default or add columns solely to make the fixture pass. Once that prerequisite is resolved, rerun a clean local replay, execute the fixture with `psql -v ON_ERROR_STOP=1 -f`, then build the two-session barrier harness against the actual server RPC.

No production schema was queried or changed during this source review. No fixture execution, two-session race, or concurrency result is claimed.
