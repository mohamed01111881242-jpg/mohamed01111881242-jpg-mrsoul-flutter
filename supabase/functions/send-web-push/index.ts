import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import webpush from "npm:web-push@3.6.7";

type Preference = {
  push_enabled: boolean;
  appointment_updates: boolean;
  prescription_updates: boolean;
  pharmacy_updates: boolean;
  delivery_updates: boolean;
  account_security_updates: boolean;
  system_announcements: boolean;
  marketing_updates: boolean;
  quiet_hours_enabled: boolean;
  quiet_hours_start: string;
  quiet_hours_end: string;
  timezone: string;
};

const json = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });

function safeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

function categoryEnabled(eventType: string, p: Preference): boolean {
  const type = eventType.toLowerCase();
  if (/appointment|booking|follow.?up/.test(type)) return p.appointment_updates;
  if (/prescription|\brx\b/.test(type)) return p.prescription_updates;
  if (/pharmacy|medicine|drug/.test(type)) return p.pharmacy_updates;
  if (/delivery|courier/.test(type)) return p.delivery_updates;
  if (/security|password|login/.test(type)) return p.account_security_updates;
  if (/system_alert|announcement/.test(type)) return p.system_announcements;
  if (/marketing|promotion/.test(type)) return p.marketing_updates;
  return true;
}

function quietNow(p: Preference, now = new Date()): boolean {
  if (!p.quiet_hours_enabled) return false;
  try {
    const parts = new Intl.DateTimeFormat("en-GB", {
      timeZone: p.timezone || "Africa/Cairo",
      hour: "2-digit",
      minute: "2-digit",
      hourCycle: "h23",
    }).formatToParts(now);
    const get = (name: string) => Number(parts.find(x => x.type === name)?.value || 0);
    const current = get("hour") * 60 + get("minute");
    const minutes = (v: string) => {
      const [h, m] = v.slice(0, 5).split(":").map(Number);
      return h * 60 + m;
    };
    const start = minutes(p.quiet_hours_start || "22:00");
    const end = minutes(p.quiet_hours_end || "08:00");
    return start === end ? true : start < end
      ? current >= start && current < end
      : current >= start || current < end;
  } catch {
    return false;
  }
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return json(405, { error: "Method not allowed" });
  const workerSecret = Deno.env.get("PUSH_WORKER_SECRET") || "";
  const supplied = req.headers.get("x-push-worker-secret") || "";
  if (!workerSecret || !safeEqual(workerSecret, supplied)) return json(401, { error: "Unauthorized" });

  const url = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const publicKey = Deno.env.get("VAPID_PUBLIC_KEY");
  const privateKey = Deno.env.get("VAPID_PRIVATE_KEY");
  const subject = Deno.env.get("VAPID_SUBJECT");
  if (!url || !serviceKey || !publicKey || !privateKey || !subject) {
    return json(503, { error: "Push sender is not configured" });
  }

  try {
    webpush.setVapidDetails(subject, publicKey, privateKey);
    const db = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
    const now = new Date().toISOString();
    const { data: notifications, error: notificationError } = await db
      .from("notifications")
      .select("id,recipient_profile_id,event_type,scheduled_for")
      .lte("scheduled_for", now)
      .order("scheduled_for", { ascending: true })
      .limit(100);
    if (notificationError) throw notificationError;

    let queued = 0, sent = 0, skipped = 0, failed = 0, expired = 0;
    for (const notification of notifications || []) {
      const [{ data: pref, error: prefError }, { data: devices, error: devicesError }] = await Promise.all([
        db.from("notification_preferences").select("*").eq("profile_id", notification.recipient_profile_id).maybeSingle(),
        db.from("notification_devices").select("id,push_token").eq("profile_id", notification.recipient_profile_id).eq("provider", "web_push").eq("is_active", true),
      ]);
      if (prefError || devicesError) { failed++; continue; }
      const p = pref as Preference | null;
      if (!p?.push_enabled || !categoryEnabled(notification.event_type, p) || quietNow(p)) { skipped++; continue; }
      for (const device of devices || []) {
        const { error: insertError } = await db.from("notification_push_deliveries")
          .upsert({ notification_id: notification.id, device_id: device.id }, { onConflict: "notification_id,device_id", ignoreDuplicates: true });
        if (insertError) { failed++; continue; }
        queued++;
      }
    }

    // Release abandoned claims after a worker crash so they can be retried.
    await db.from("notification_push_deliveries")
      .update({ status: "pending", locked_at: null, updated_at: now })
      .eq("status", "processing")
      .lt("locked_at", new Date(Date.now() - 10 * 60 * 1000).toISOString());

    const { data: pending, error: pendingError } = await db.from("notification_push_deliveries")
      .select("id,notification_id,device_id,attempt_count")
      .eq("status", "pending")
      .lte("next_attempt_at", now)
      .lt("attempt_count", 5)
      .order("created_at", { ascending: true })
      .limit(100);
    if (pendingError) throw pendingError;

    for (const item of pending || []) {
      const { data: claim } = await db.from("notification_push_deliveries")
        .update({ status: "processing", locked_at: now, attempt_count: item.attempt_count + 1, updated_at: now })
        .eq("id", item.id).eq("status", "pending").select("id").maybeSingle();
      if (!claim) continue;

      const [{ data: device }, { data: notification }] = await Promise.all([
        db.from("notification_devices").select("id,push_token").eq("id", item.device_id).eq("is_active", true).maybeSingle(),
        db.from("notifications").select("id").eq("id", item.notification_id).maybeSingle(),
      ]);
      if (!device || !notification) {
        await db.from("notification_push_deliveries").update({ status: "failed", last_error: "Device or notification no longer available", updated_at: new Date().toISOString() }).eq("id", item.id);
        failed++;
        continue;
      }

      try {
        const subscription = JSON.parse(device.push_token);
        await webpush.sendNotification(subscription, JSON.stringify({
          title: "موعدك فارما",
          body: "لديك إشعار جديد. افتح المنصة لمعرفة التفاصيل.",
          tag: "mawedak-" + notification.id,
          data: { url: "/prototype/" }
        }), { TTL: 60 * 60, urgency: "normal" });
        await db.from("notification_push_deliveries").update({
          status: "sent", sent_at: new Date().toISOString(), locked_at: null, last_error: null, updated_at: new Date().toISOString()
        }).eq("id", item.id);
        sent++;
      } catch (error) {
        const message = String(error instanceof Error ? error.message : error).slice(0, 500);
        const statusCode = Number((error as { statusCode?: number })?.statusCode || 0);
        if (statusCode === 404 || statusCode === 410) {
          await db.from("notification_devices").update({ is_active: false, updated_at: new Date().toISOString() }).eq("id", device.id);
          await db.from("notification_push_deliveries").update({ status: "failed", last_error: "Push subscription expired", locked_at: null, updated_at: new Date().toISOString() }).eq("id", item.id);
          expired++;
        } else {
          const exhausted = item.attempt_count + 1 >= 5;
          const delay = Math.min(60 * 60, 30 * (2 ** item.attempt_count));
          await db.from("notification_push_deliveries").update({
            status: exhausted ? "failed" : "pending",
            next_attempt_at: new Date(Date.now() + delay * 1000).toISOString(),
            locked_at: null, last_error: message, updated_at: new Date().toISOString()
          }).eq("id", item.id);
          failed++;
        }
      }
    }
    return json(200, { ok: true, scanned: notifications?.length || 0, queued, sent, skipped, failed, expired });
  } catch (error) {
    return json(500, { error: String(error instanceof Error ? error.message : error).slice(0, 300) });
  }
});
