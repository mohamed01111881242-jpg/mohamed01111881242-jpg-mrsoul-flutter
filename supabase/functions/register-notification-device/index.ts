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
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!url || !serviceKey) return json(500, { error: "Server configuration is incomplete" });

    const bearer = req.headers.get("Authorization") ?? "";
    const token = bearer.replace(/^Bearer\s+/i, "").trim();
    if (!token) return json(401, { error: "يجب تسجيل الدخول أولاً." });

    const admin = createClient(url, serviceKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: authData, error: authError } = await admin.auth.getUser(token);
    if (authError || !authData.user) return json(401, { error: "جلسة الدخول غير صالحة." });

    const body = await req.json();
    const provider = body.provider;
    const platform = body.platform;
    const pushToken = typeof body.push_token === "string" ? body.push_token.trim() : "";
    const consent = body.push_consent === true;
    const deviceLabel = typeof body.device_label === "string" ? body.device_label.trim().slice(0, 120) : null;

    if (provider !== "fcm" && provider !== "web_push") return json(400, { error: "مزود الإشعارات غير مدعوم." });
    if (!["web", "android", "ios"].includes(platform)) return json(400, { error: "نوع الجهاز غير صحيح." });
    if (pushToken.length < 20 || pushToken.length > 4096) return json(400, { error: "رمز الجهاز غير صالح." });
    if (!consent) return json(400, { error: "يجب الحصول على موافقة المستخدم قبل تفعيل الإشعارات." });

    const { data: profile, error: profileError } = await admin
      .from("profiles")
      .select("id,is_active")
      .eq("user_id", authData.user.id)
      .maybeSingle();
    if (profileError || !profile || profile.is_active !== true) return json(403, { error: "الحساب غير نشط أو غير مسجل في المنصة." });

    const { data: existing, error: lookupError } = await admin
      .from("notification_devices")
      .select("id,profile_id")
      .eq("provider", provider)
      .eq("push_token", pushToken)
      .maybeSingle();
    if (lookupError) return json(500, { error: "تعذر التحقق من تسجيل الجهاز." });
    if (existing && existing.profile_id !== profile.id) {
      return json(409, { error: "رمز الجهاز مرتبط بحساب آخر. ألغِ تسجيله من الحساب السابق أولاً." });
    }

    const deviceData = {
      profile_id: profile.id,
      provider,
      platform,
      push_token: pushToken,
      device_label: deviceLabel,
      is_active: true,
      last_seen_at: new Date().toISOString(),
      updated_at: new Date().toISOString(),
    };

    const write = existing
      ? await admin.from("notification_devices").update(deviceData).eq("id", existing.id)
      : await admin.from("notification_devices").insert(deviceData);
    if (write.error) return json(500, { error: "تعذر حفظ تسجيل الجهاز." });

    const { error: preferenceError } = await admin
      .from("notification_preferences")
      .upsert({ profile_id: profile.id, push_enabled: true, updated_at: new Date().toISOString() }, { onConflict: "profile_id" });
    if (preferenceError) return json(500, { error: "تم تسجيل الجهاز لكن تعذر تفعيل تفضيل Push." });

    return json(200, { ok: true, message: "تم تسجيل الجهاز وتفعيل إشعارات Push بعد موافقتك." });
  } catch {
    return json(400, { error: "تعذر معالجة طلب تسجيل الجهاز." });
  }
});