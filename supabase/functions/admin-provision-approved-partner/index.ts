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
  const url = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !serviceKey) return json(500, { error: "Server configuration is incomplete" });

  const token = (req.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "").trim();
  if (!token) return json(401, { error: "يجب تسجيل الدخول بحساب الإدارة." });
  const db = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });

  try {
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
      .select("id,user_id,requested_role,status,contact_email").eq("id", applicationId).maybeSingle();
    if (appError || !app) return json(404, { error: "الطلب غير موجود أو لم يتم تجهيز جدول طلبات الشركاء." });
    if (app.status !== "approved" && app.status !== "provisioned")
      return json(409, { error: "يجب اعتماد الطلب من الإدارة أولاً." });

    const { data: identity, error: identityError } = await db.auth.admin.getUserById(app.user_id);
    if (identityError || !identity.user || identity.user.email?.toLowerCase() !== app.contact_email.toLowerCase())
      return json(409, { error: "هوية مقدم الطلب لا تطابق بيانات الطلب." });

    const idempotencyKey = "provision:" + applicationId;
    const { data, error } = await db.rpc("provision_approved_partner", {
      p_application_id: applicationId,
      p_admin_profile_id: actor.id,
      p_idempotency_key: idempotencyKey,
    });
    if (error) {
      await db.from("partner_provisioning_events").insert({
        application_id: app.id, applicant_user_id: app.user_id, actor_admin_profile_id: actor.id,
        action: "provision", outcome: "failed",
        idempotency_key: "provision-failed:" + applicationId + ":" + crypto.randomUUID(),
        details: { code: "provision_rpc_failed", message: error.message.slice(0, 500) },
      });
      return json(409, { error: "لم يكتمل إنشاء الحساب؛ لم يتم تفعيل أي صلاحية. راجع سجل التدقيق ثم أعد المحاولة بعد معالجة السبب." });
    }
    return json(200, {
      message: data?.status === "already_provisioned" ? "الحساب منشأ بالفعل، ولم يتم إنشاء نسخة ثانية." : "تم إنشاء ملف الشريك بنجاح. الحساب غير نشط حتى التحقق والتفعيل النهائي من الإدارة.",
      result: data,
      activation_required: true,
    });
  } catch (_error) {
    return json(500, { error: "حدث خطأ غير متوقع أثناء تنفيذ إنشاء حساب الشريك." });
  }
});
