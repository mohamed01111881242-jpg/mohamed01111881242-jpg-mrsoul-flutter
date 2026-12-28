import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

Deno.serve(async (req: Request) => {
  const json = (status: number, body: Record<string, unknown>) =>
    new Response(JSON.stringify(body), {
      status,
      headers: { ...cors, "Content-Type": "application/json" },
    });

  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json(405, { error: "Method not allowed" });

  try {
    const url = Deno.env.get("SUPABASE_URL");
    const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!url || !key) return json(500, { error: "Server configuration is incomplete" });

    // Accept only a standard Bearer token; do not pass the prefix to getUser().
    const authorization = req.headers.get("Authorization") ?? "";
    const match = authorization.match(/^Bearer\s+(.+)$/i);
    if (!match) return json(401, { error: "يجب تسجيل الدخول أولاً." });
    const token = match[1].trim();

    const admin = createClient(url, key, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: auth, error: authErr } = await admin.auth.getUser(token);
    if (authErr || !auth.user) return json(401, { error: "جلسة الدخول غير صالحة." });

    const { data: actor, error: actorErr } = await admin
      .from("profiles")
      .select("id,role,is_active")
      .eq("user_id", auth.user.id)
      .maybeSingle();

    if (actorErr || !actor || actor.role !== "admin" || actor.is_active !== true) {
      return json(403, { error: "إنشاء حسابات الدعم متاح لمدير النظام النشط فقط." });
    }

    let body: Record<string, unknown>;
    try {
      body = await req.json();
    } catch {
      return json(400, { error: "بيانات الطلب غير صالحة." });
    }

    const full_name = String(body.full_name ?? "").trim();
    const email = String(body.email ?? "").trim().toLowerCase();
    const phone = String(body.phone ?? "").trim();

    if (full_name.length < 2 || full_name.length > 120) {
      return json(400, { error: "اكتب اسم الموظف بشكل صحيح." });
    }
    if (email.length > 254 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
      return json(400, { error: "البريد الإلكتروني غير صحيح." });
    }
    if (phone.length < 7 || phone.length > 25) {
      return json(400, { error: "اكتب رقم هاتف صحيح." });
    }

    const { data: invited, error: inviteErr } = await admin.auth.admin.inviteUserByEmail(email, {
      data: { full_name, requested_role: "support_agent" },
    });
    if (inviteErr || !invited.user) {
      return json(400, { error: inviteErr?.message ?? "تعذر إرسال دعوة البريد الإلكتروني." });
    }

    const { data: profile, error: profileErr } = await admin
      .from("profiles")
      .insert({
        user_id: invited.user.id,
        full_name,
        phone,
        role: "support_agent",
        area: "العبور",
        is_active: false,
      })
      .select("id,full_name,phone,role,is_active")
      .single();

    if (profileErr) {
      await admin.auth.admin.deleteUser(invited.user.id);
      return json(500, { error: "تعذر إنشاء ملف الموظف: " + profileErr.message });
    }

    const { error: agentErr } = await admin.from("support_agents").insert({
      profile_id: profile.id,
      is_active: false,
      can_reply: true,
      created_by: actor.id,
    });

    if (agentErr) {
      await admin.from("profiles").delete().eq("id", profile.id);
      await admin.auth.admin.deleteUser(invited.user.id);
      return json(500, { error: "تعذر إعداد صلاحيات موظف الدعم: " + agentErr.message });
    }

    return json(200, {
      message: "تم إرسال دعوة الموظف. الحساب موقوف لحين مراجعة الإدارة وتفعيل الصلاحيات.",
      agent: profile,
    });
  } catch {
    return json(500, { error: "حدث خطأ غير متوقع أثناء إنشاء حساب الدعم." });
  }
});
