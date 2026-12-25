# Architecture

## Existing hosted components

- **Supabase**: authentication, PostgreSQL data, row-level security, storage policies, scheduled reminders.
- **Vercel**: existing prototype website and management preview.
- **GitHub**: this repository is being prepared as the source-control home; application source is not yet fully restored here.

## Main domains

- Identity and roles: patient, doctor, admin, clinic, pharmacy, courier, diagnostic center.
- Booking: service areas, facilities, specialties, clinics, doctors, appointments.
- Prescriptions: doctor-authored prescriptions and medicine items.
- Pharmacy fulfillment: pharmacy availability, patient approval of split fulfillment, pharmacy orders.
- Delivery: delivery jobs, stops, courier events, distance audit, courier ledger.
- Diagnostics: centers, test catalog, diagnostic orders, results and release to patient.
- Notifications: appointment and follow-up reminders, in-app notification records.
- Administration: settings, operational audit, commission reporting.

## Data-flow principles

1. Patient selects a requested time and clinic/doctor, then confirms the consultation price.
2. Doctor records the prescription and optional follow-up date.
3. Patient reviews pharmacy allocation and prices before confirming fulfillment.
4. Courier receives a job with pharmacy stops and the patient destination.
5. Map distance is used for fee calculation; GPS is retained for review/audit.
6. Diagnostic results are visible to patients only after release.

## Deployment safety

The existing Vercel project must not be overwritten or automatically reconnected until the restored source is reviewed and a preview build passes. Existing production URLs and database data are to be preserved.


## تحديث معماري وحالة التنفيذ — 2026-12-25

هذا القسم يحدّث الوصف التاريخي في المقدمة: مصدر الأساس تمت استعادته ومزامنته إلى `main`، لذلك لم يعد دقيقًا وصف المستودع الحالي بأنه لا يحتوي على مصدر التطبيق المستعاد. مع ذلك، لا يعني وجود الكود أن كل الوحدات منشورة أو مختبرة end-to-end.

### حدود النشر والبيانات
- منصة «معارف» و«موعدك فارما» يظلان نطاقين منفصلين وظيفيًا؛ التكامل المقصود عبر API وصلاحيات واضحة، لا دمج عشوائي لبيانات المرضى مع بيانات المنصة العامة.
- قاعدة Supabase الحالية منفصلة للمشروع. لا تُنشر مفاتيح service-role في المتصفح أو Git.
- معاينة Vercel المعزولة READY لكنها محمية بـ SSO. العرض العام المنفصل محاكاة فقط ببيانات اصطناعية.
- مشروع الإنتاج لا يُغيّر، ولا تُعطّل حماية SSO، ولا تُطبّق ترحيلات أو إعدادات مدفوعة دون موافقة صريحة.

### حد أمان التوصيل
- حساب رسوم التوصيل يعتمد على مسافة الخريطة من مزود خاص معتمد؛ GPS للمراجعة فقط.
- وظيفة بدء التوصيل الحية مصممة للفشل الآمن عند غياب إعداد محرك المسارات الخاص. لا تُرسل إحداثيات مرضى إلى OSRM demo أو خدمات عامة غير معتمدة.
- يمكن إكمال العرض والاختبارات باستخدام إحداثيات اصطناعية. توفير الخادم الخاص شرط قبل تشغيل التوصيل الحقيقي، وليس شرطًا لإكمال بقية التطوير التجريبي.
- لا توجد رحلة تشغيل كاملة مثبتة بحسابات مريض وطبيب وصيدليتين ومندوب؛ لذلك يظل الإطلاق الحقيقي محجوبًا حتى اكتمال اختبارات الأدوار والموافقات القانونية والسريرية والتشغيلية.
