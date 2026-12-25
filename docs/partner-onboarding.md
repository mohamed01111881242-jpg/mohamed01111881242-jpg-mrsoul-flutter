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
