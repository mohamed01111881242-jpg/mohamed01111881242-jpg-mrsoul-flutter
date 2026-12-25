import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json(405, { error: "Method not allowed" });

  try {
    const url = Deno.env.get("SUPABASE_URL");
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!url || !serviceKey) return json(500, { error: "Server configuration is incomplete" });

    const token = (req.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
    if (!token) return json(401, { error: "يجب تسجيل الدخول بحساب الإدارة." });

    const db = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
    const { data: authData, error: authError } = await db.auth.getUser(token);
    if (authError || !authData.user) return json(401, { error: "جلسة الإدارة غير صالحة." });

    const { data: actor, error: actorError } = await db.from("profiles")
      .select("id,role,is_active").eq("user_id", authData.user.id).maybeSingle();
    if (actorError || !actor || actor.role !== "admin" || actor.is_active !== true)
      return json(403, { error: "هذه العملية متاحة لمدير النظام النشط فقط." });

    const body = await req.json().catch(() => ({}));
    const applicationId = String(body.application_id ?? "");
    if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(applicationId))
      return json(400, { error: "رقم الطلب غير صحيح." });

    const { data: app, error: appError } = await db.from("role_applications")
      .select("id,user_id,requested_role,full_name,contact_email,phone,area,organization_name,facility_address,requested_specialty_ids,pharmacy_license_number,professional_registration,status,courier_kind,assigned_pharmacy_id,facility_type,facility_license_number")
      .eq("id", applicationId).maybeSingle();
    if (appError) return json(503, { error: "جدول طلبات الشركاء غير جاهز. طبّق Migration بعد اختبارها أولاً." });
    if (!app) return json(404, { error: "الطلب غير موجود." });

    const checks: Array<{ code: string; label: string; ok: boolean; detail: string }> = [];
    const add = (code: string, label: string, ok: boolean, detail: string) => checks.push({ code, label, ok, detail });
    add("review_state", "حالة الطلب", app.status === "approved", app.status === "approved" ? "الطلب حاصل على موافقة الإدارة." : "يجب موافقة الإدارة على الطلب أولاً.");

    const { data: applicantAuth, error: applicantAuthError } = await db.auth.admin.getUserById(app.user_id);
    add("auth_identity", "هوية مقدم الطلب", !applicantAuthError && !!applicantAuth.user,
      applicantAuthError || !applicantAuth.user ? "تعذر العثور على هوية Auth المرتبطة بالطلب." : "تم العثور على هوية Auth الأصلية.");

    if (applicantAuth?.user) {
      const emailMatches = String(applicantAuth.user.email ?? "").toLowerCase() === String(app.contact_email).toLowerCase();
      add("email_match", "مطابقة البريد", emailMatches, emailMatches ? "البريد مطابق لهوية تسجيل الدخول." : "بريد الطلب لا يطابق بريد حساب مقدم الطلب.");
    } else add("email_match", "مطابقة البريد", false, "لا يمكن التحقق قبل العثور على هوية Auth.");

    const { data: existingProfile, error: profileError } = await db.from("profiles")
      .select("id,user_id,role,is_active,full_name,area").eq("user_id", app.user_id).maybeSingle();
    if (profileError) return json(503, { error: "تعذر فحص ملف المستخدم الحالي." });
    const noExistingProfile = !existingProfile;
    add("profile_conflict", "عدم وجود ملف مستخدم سابق", noExistingProfile,
      noExistingProfile ? "لا يوجد ملف مستخدم بعد." :
      existingProfile.role === "patient" ? "الحساب الحالي مريض. يمنع تحويله تلقائياً أو المساس بسجل المريض." :
      existingProfile.role === app.requested_role ? "يوجد ملف بنفس الدور بالفعل؛ يلزم فحصه يدويًا ومنع إنشاء ملف مكرر." :
      "يوجد ملف بدور مختلف؛ يلزم حل التعارض يدويًا.");

    if (app.requested_role === "doctor") {
      const ids = Array.isArray(app.requested_specialty_ids) ? app.requested_specialty_ids : [];
      const { data: activeSpecialties, error: specialtyError } = await db.from("medical_specialties")
        .select("id").in("id", ids).eq("is_active", true);
      const specialtiesOk = !specialtyError && ids.length > 0 && (activeSpecialties ?? []).length === ids.length;
      add("doctor_specialties", "تخصصات الطبيب", specialtiesOk,
        specialtyError ? "تعذر التحقق من قائمة التخصصات." :
        specialtiesOk ? "كل التخصصات المطلوبة موجودة ونشطة." : "هناك تخصصات ناقصة أو غير نشطة.");
    }

    if (app.requested_role === "pharmacy") {
      const addressOk = String(app.facility_address ?? "").trim().length >= 8;
      const nameOk = String(app.organization_name ?? "").trim().length >= 2;
      const licenseOk = String(app.pharmacy_license_number ?? "").trim().length >= 4;
      add("pharmacy_documents", "بيانات الصيدلية", addressOk && nameOk && licenseOk,
        addressOk && nameOk && licenseOk ? "الاسم والعنوان ورقم الترخيص موجودة؛ يلزم التحقق البشري من المستند الأصلي." : "اسم الصيدلية أو العنوان أو رقم الترخيص ناقص.");
      if (licenseOk) {
        const normalizeLicense = (value: string) => value.trim().toLowerCase().replace(/\s+/g, "");
        const requestedLicense = normalizeLicense(app.pharmacy_license_number);
        let duplicateFound = false;
        let duplicateError: unknown = null;
        let offset = 0;
        const pageSize = 500;
        while (!duplicateFound && !duplicateError) {
          const { data: rows, error } = await db.from("pharmacies")
            .select("id,license_number").not("license_number", "is", null)
            .range(offset, offset + pageSize - 1);
          if (error) { duplicateError = error; break; }
          const batch = rows ?? [];
          duplicateFound = batch.some(row => normalizeLicense(String(row.license_number ?? "")) === requestedLicense);
          if (batch.length < pageSize) break;
          offset += pageSize;
        }
        add("pharmacy_license_unique", "عدم تكرار الترخيص", !duplicateError && !duplicateFound,
          duplicateError ? "تعذر فحص تكرار الترخيص." : duplicateFound ? "رقم الترخيص مستخدم بالفعل بعد توحيد المسافات وحالة الأحرف." : "لم يظهر ترخيص مطابق بعد توحيد المسافات وحالة الأحرف.");
      }
    }

    if (app.requested_role === "diagnostic_center") {
      const addressOk = String(app.facility_address ?? "").trim().length >= 8;
      const nameOk = String(app.organization_name ?? "").trim().length >= 2;
      const typeOk = ["laboratory","radiology","both"].includes(app.facility_type);
      const licenseOk = String(app.facility_license_number ?? "").trim().length >= 4;
      add("facility_identity", "بيانات مركز التشخيص", addressOk && nameOk && typeOk && licenseOk,
        addressOk && nameOk && typeOk && licenseOk ? "الاسم والعنوان والنوع ورقم الترخيص موجودة؛ يلزم فحص المستند الأصلي." : "استكمل اسم المنشأة والعنوان ونوع المركز ورقم الترخيص.");
    }

    if (app.requested_role === "courier") {
      const kindOk = ["platform","pharmacy"].includes(app.courier_kind);
      let affiliationOk = app.courier_kind === "platform" ? !app.assigned_pharmacy_id : false;
      if (app.courier_kind === "pharmacy" && app.assigned_pharmacy_id) {
        const { data: linkedPharmacy, error: linkedPharmacyError } = await db.from("pharmacies")
          .select("id").eq("id", app.assigned_pharmacy_id).eq("is_active", true).eq("is_verified", true).eq("delivery_available", true).maybeSingle();
        affiliationOk = !linkedPharmacyError && !!linkedPharmacy;
      }
      const phoneOk = String(app.phone ?? "").trim().length >= 7;
      add("courier_assignment", "نوع المندوب وربطه", kindOk && affiliationOk && phoneOk,
        !kindOk ? "حدد مندوب منصة أو مندوب صيدلية." :
        !affiliationOk ? "مندوب الصيدلية يحتاج صيدلية نشطة وموثقة ومفعّل لديها التوصيل، ومندوب المنصة لا يرتبط بصيدلية." :
        "نوع المندوب والارتباط ورقم التواصل مستوفاة.");
    }

    const blockers = checks.filter(x => !x.ok);
    const { error: auditError } = await db.from("partner_provisioning_events").insert({
      application_id: app.id,
      applicant_user_id: app.user_id,
      actor_admin_profile_id: actor.id,
      action: "preflight",
      outcome: blockers.length ? "blocked" : "succeeded",
      idempotency_key: "preflight:" + app.id + ":" + crypto.randomUUID(),
      details: { check_codes: checks.map(x => ({ code: x.code, ok: x.ok })) },
    });
    if (auditError) return json(503, { error: "تعذر تسجيل الفحص في سجل التدقيق؛ لم يتم تنفيذ أي إنشاء." });

    return json(200, {
      application_id: app.id,
      requested_role: app.requested_role,
      applicant_user_id: app.user_id,
      preflight_only: true,
      provisioning_performed: false,
      ready_for_manual_document_review: blockers.length === 0,
      checks,
      blockers,
      warning: "هذا فحص تمهيدي فقط؛ لا ينشئ حساباً ولا يفعّل دوراً ولا يرسل دعوة. لا بد من مراجعة المستندات الأصلية وموافقة الإدارة قبل أي إنشاء.",
    });
  } catch (_error) {
    return json(500, { error: "حدث خطأ غير متوقع أثناء الفحص التمهيدي." });
  }
});
