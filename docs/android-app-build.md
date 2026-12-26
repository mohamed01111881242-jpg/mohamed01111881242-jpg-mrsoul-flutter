# موعدك فارما — تطبيقات Android المنفصلة

## المنتج

يتم بناء أربعة تطبيقات Android مستقلة بدل تثبيت واحد مشترك:

| الدور | اسم التطبيق | Android application ID | شاشة البداية |
|---|---|---|---|
| المريض | موعدك فارما - المريض | `com.mawaedak.pharma.patient` | `prototype/patient/account.html` |
| الطبيب | موعدك فارما - الطبيب | `com.mawaedak.pharma.doctor` | `prototype/doctor/appointments.html` |
| الصيدلية | موعدك فارما - الصيدلية | `com.mawaedak.pharma.pharmacy` | `prototype/pharmacy/index.html` |
| المندوب | موعدك فارما - المندوب | `com.mawaedak.pharma.courier` | `prototype/courier/index.html` |

لكل تطبيق معرف Android مستقل واسم مستقل وملف APK مستقل. تستخدم التطبيقات قاعدة الخدمات نفسها، وتظل صلاحيات الدور مفروضة من Supabase/RLS والخادم؛ إخفاء شاشة أو تغيير نقطة البداية ليس حدًا أمنيًا.

## بناء تطبيق واحد محليًا

المتطلبات: Node.js 24 وJava 21 وAndroid SDK API 36 وBuild Tools 36.0.0.

```sh
npm install
node scripts/sync-mobile-web.mjs patient
npx cap add android
npx cap sync android
cd android
./gradlew assembleDebug
```

استبدل `patient` بأحد: `doctor` أو `pharmacy` أو `courier`. عند البناء التالي في نفس مجلد العمل، احذف مجلد `android` أولًا أو استخدم نسخة عمل نظيفة، لأن Capacitor يحتفظ بمعرف التطبيق داخل المشروع الأصلي.

## بناء CI

ملف GitHub Actions يبني التطبيقات الأربعة في مصفوفة وظائف مستقلة، ويرفع Artifact مستقلًا لكل دور:
- `mawedak-android-patient`
- `mawedak-android-doctor`
- `mawedak-android-pharmacy`
- `mawedak-android-courier`

كل ملف ناتج حاليًا Debug APK للتجربة المغلقة، وليس إصدار متجر موقعًا. يلزم إعداد مفتاح توقيع Release آمن خارج Git، ثم بناء AAB/APK موقع والتحقق من سياسة كل متجر قبل التوزيع العام.

## حدود مهمة

- التطبيقات الأربعة أغلفة مستقلة تبدأ من صفحة الدور المخصصة، لكنها تشارك مصدر الويب والخدمات الخلفية. لا يعني ذلك أن كل تدفق داخل كل بوابة اكتمل.
- يجب اختبار كل تطبيق بحساب الدور الصحيح. لا توجد حسابات تجريبية تلقائية للطبيب أو الصيدلية أو المندوب.
- لا يوجد في هذا التغيير إعداد إشعارات صوتية تعمل باستمرار في الخلفية.
- لا توجد تغييرات على Supabase الإنتاج أو Vercel أو بيانات المرضى.
- لا تستخدم بيانات مرضى حقيقية قبل إغلاق بوابات الجاهزية والمراجعة الطبية والقانونية.
