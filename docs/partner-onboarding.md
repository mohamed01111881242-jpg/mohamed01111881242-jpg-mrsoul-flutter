# طلبات انضمام الشركاء

## النطاق
- يسمح للمستخدم بإنشاء/استخدام حساب Auth ثم إرسال طلب لدور طبيب أو صيدلية أو مندوب أو مركز تشخيص.
- الطلب لا يغيّر دور `profiles` ولا ينشئ حساب تشغيل نشطًا.
- يراجع الأدمن الطلبات من `prototype/admin/applications.html`، ويمكنه وضعها قيد المراجعة أو رفضها أو تسجيل أنها أُنجزت بعد إنشاء الحساب والتحقق خارج شاشة الطلب.
- لا توجد صلاحيات تشغيلية للمستخدم لمجرد إرسال الطلب.

## ضوابط قاعدة البيانات
- كل طلب مرتبط بمستخدم Auth، ولا يمكن للمستخدم إرسال طلب باسم مستخدم آخر.
- البريد يجب أن يطابق البريد الموجود في JWT.
- المتقدم يستطيع قراءة طلباته فقط؛ لا توجد سياسة حذف أو تعديل للمستخدم.
- الإدارة النشطة فقط تستطيع قراءة كل الطلبات وتحديثها.
- يوجد قيد يمنع وجود طلبين مفتوحين لنفس الدور للمستخدم نفسه.

## قبل الدمج أو التطبيق
- شغّل migration على قاعدة بيانات disposable/staging، وليس قاعدة الإنتاج.
- اختبر INSERT/SELECT/UPDATE كـ anon ومريض وطبيب وصيدلية ومندوب وأدمن.
- تحقق من عدم قدرة مقدم الطلب على ترقية حالته أو إضافة ملاحظة إدارية.
- اربط عملية إنشاء حساب الدور بإجراء Edge Function إداري موثوق قبل وضع الحالة `provisioned`.
- راجع سياسة الاحتفاظ ببيانات طلبات الانضمام وإشعار الخصوصية.

## ملفات هذه الدفعة
- `supabase/migrations/20261225150000_partner_role_applications.sql`
- `prototype/partners/apply.html`
- `prototype/admin/applications.html`

هذه الدفعة لا تنشئ حسابات طبية تلقائيًا ولا تطبق migration على قاعدة الإنتاج.


## Review integrity hardening (branch update)

- Applicant identity fields and requested role are immutable after submission.
- The review trigger permits only the review states `reviewing` and `rejected`; a rejected application cannot be reopened through this screen.
- Every review update must record the currently authenticated active admin profile and a review timestamp.
- The trigger function has direct EXECUTE revoked from PUBLIC, anon, and authenticated roles.
- The admin screen is a review queue only. It does not claim that a professional account has been provisioned.
- Provisioning is intentionally not connected yet: the existing doctor and courier functions invite a new email identity, and the pharmacy-courier function creates a courier attached to an existing pharmacy. None is a verified applicant-identity-preserving pharmacy account provisioner.
- Do not apply the migration to production or mark any applicant as operational until an isolated database test and role-specific provisioning design pass.


## Partner application data completeness

The application form now collects role-specific verification data:
- Doctor: one or more active medical specialty IDs.
- Pharmacy: facility address and pharmacy license number.
- Diagnostic center: facility address.
- All applicants: name, contact phone, service area, and optional organization/registration details.

The migration adds `facility_address`, `requested_specialty_ids`, and `pharmacy_license_number`, protects them as immutable applicant fields after submission, and adds database checks so doctor applications cannot omit specialties, pharmacies cannot omit license numbers, and pharmacy/diagnostic-center applications cannot omit a minimally complete address.

The admin review queue resolves specialty IDs to readable specialty names and shows facility address and license data. Applicant portal now supports explicit sign-out.

## Provisioning boundary — intentionally not automated yet

The existing server functions are not safe drop-in provisioners for these applications:
- `admin-create-doctor` invites a new Auth identity and inserts a new doctor profile; using it for an existing applicant would create a duplicate identity.
- `admin-create-courier` also invites a new identity and creates a new platform-courier profile.
- `admin-create-pharmacy-courier` invites a new courier identity and requires an already-active, verified pharmacy. It is not a pharmacy-account creator.
- No verified pharmacy-owner provisioning function is present.
- Existing applicants may already have patient profiles and possibly patient history. A future provisioner must not silently overwrite a patient account or orphan its records.

Required design before implementation:
1. Admin selects a specific pending application and confirms identity/verification evidence.
2. A server-side function receives only the application ID and an explicit approved action; it derives applicant user ID, email, role, and submitted details from the database, never from browser-supplied identity fields.
3. It verifies the caller's active admin role, application state, applicant's current Auth identity, existing profile role and patient-history conflicts, required documents, active specialty IDs, service-area eligibility, and pharmacy prerequisites.
4. It provisions or rejects safely and idempotently; never sends a second invite to a different identity.
5. It writes a server-side audit record and transitions the application only after the profile and role-specific records are committed.
6. Pharmacy onboarding is a distinct flow requiring facility verification and a pharmacy record; courier onboarding must explicitly choose platform or pharmacy affiliation.
7. Any failure rolls back created records and leaves the application in a retryable review state.

No Edge Function has been deployed or invoked for partner provisioning. The current UI remains a review-only queue.


## Provisioning audit events

The migration now defines `partner_provisioning_events` as a server-written audit trail. It records the application, applicant identity, active admin actor, action (preflight/provision/reject/rollback), outcome, unique idempotency key, bounded JSON details, and timestamp. Authenticated browser users receive SELECT only through the active-admin policy; there is no browser INSERT/UPDATE/DELETE policy. The future Edge Function must write audit events server-side and must not place secrets, full identity documents, or patient clinical data in the JSON details.

The unique idempotency key is intended to prevent duplicate provisioning attempts from repeated clicks/retries. The event table is audit infrastructure only: it does not itself provision or activate an account.


## Admin preflight before provisioning

A new branch-only Edge Function, `admin-preflight-partner-application`, provides a read-only readiness check for a single application ID. It verifies the caller's active-admin identity, application review state, original Auth identity and email match, existing profile conflicts, active doctor specialties, pharmacy license duplication, and minimum facility/contact data. It blocks every existing profile, including patient profiles, so no patient account can be converted or overwritten automatically.

The admin review card includes a "فحص جاهزية الطلب" action that invokes this function. The function writes a minimal preflight event to `partner_provisioning_events` (check codes and pass/fail only; no secrets or clinical data). If audit insertion fails, it fails closed and does not report a successful preflight.

This is intentionally preflight-only: it never creates Auth users, changes profile roles, activates accounts, creates pharmacy/clinic rows, or sends invitations. It must not be deployed until the partner-application migration is tested and applied in the intended environment.
