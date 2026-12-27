/* Mawa3edak Pharma — explicit opt-in Web Push registration.
 * The public VAPID key is fetched from a server endpoint; the private key
 * never leaves Supabase. No permission prompt appears before the user clicks.
 */
(() => {
  if (window.__mawedakWebPushLoaded) return;
  window.__mawedakWebPushLoaded = true;

  const SUPABASE_URL = "https://fsyfuscyctoblubatcxe.supabase.co";
  const SUPABASE_KEY = "sb_publishable__QR2woMXJKQUDfEbePjMUw_tZna2XdX";
  const CONFIG_URL = SUPABASE_URL + "/functions/v1/get-web-push-config";
  const FUNCTION_URL = SUPABASE_URL + "/functions/v1/register-notification-device";

  const toUint8Array = value => {
    const padding = "=".repeat((4 - value.length % 4) % 4);
    const base64 = (value + padding).replace(/-/g, "+").replace(/_/g, "/");
    const raw = atob(base64);
    return Uint8Array.from(raw, char => char.charCodeAt(0));
  };

  async function loadPublicKey() {
    const response = await fetch(CONFIG_URL, { method: "GET", headers: { "apikey": SUPABASE_KEY } });
    const result = await response.json().catch(() => ({}));
    if (!response.ok || typeof result.publicKey !== "string") {
      throw new Error(result.error || "تعذر تحميل إعدادات إشعارات الهاتف من الخادم.");
    }
    return result.publicKey.trim();
  }

  function mount() {
    const card = document.getElementById("mpNotifyPrefsCard");
    if (!card || document.getElementById("mpnpEnablePush")) return false;
    const note = card.querySelector(".mpnp-note");
    if (!note) return false;

    const button = document.createElement("button");
    button.id = "mpnpEnablePush";
    button.type = "button";
    button.className = "mpnp-btn primary";
    button.textContent = "تفعيل إشعارات الهاتف على هذا المتصفح";
    button.style.margin = "8px 0";
    const status = document.createElement("div");
    status.id = "mpnpPushStatus";
    status.className = "mpnp-status";
    status.setAttribute("role", "status");
    status.setAttribute("aria-live", "polite");
    note.insertAdjacentElement("afterend", button);
    button.insertAdjacentElement("afterend", status);

    const say = (message, error = false) => {
      status.textContent = message;
      status.style.color = error ? "#a33" : "#526674";
    };

    button.addEventListener("click", async () => {
      button.disabled = true;
      try {
        if (!("serviceWorker" in navigator) || !("PushManager" in window) || !("Notification" in window)) {
          say("هذا المتصفح لا يدعم Web Push. استخدم متصفحًا حديثًا يدعم إشعارات الويب.", true);
          return;
        }
        if (!window.isSecureContext) {
          say("يلزم فتح المنصة عبر HTTPS لتفعيل الإشعارات.", true);
          return;
        }
        const client = window.__mawedakNotificationClient;
        if (!client) throw new Error("تعذر الاتصال بحسابك. أعد تحميل الصفحة ثم سجّل الدخول.");
        const { data: sessionData, error: sessionError } = await client.auth.getSession();
        if (sessionError || !sessionData?.session?.access_token) throw new Error("سجّل الدخول أولًا.");

        // Fetch configuration before requesting permission to avoid a useless grant.
        const vapidKey = await loadPublicKey();
        const permission = await Notification.requestPermission();
        if (permission !== "granted") {
          say("لم تمنح إذن الإشعارات. لم يتم تسجيل الجهاز.", true);
          return;
        }

        const registration = await navigator.serviceWorker.register("/prototype/notification-sw.js", { scope: "/prototype/" });
        await navigator.serviceWorker.ready;
        let subscription = await registration.pushManager.getSubscription();
        if (!subscription) {
          subscription = await registration.pushManager.subscribe({
            userVisibleOnly: true,
            applicationServerKey: toUint8Array(vapidKey)
          });
        }

        const response = await fetch(FUNCTION_URL, {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            "apikey": SUPABASE_KEY,
            "Authorization": "Bearer " + sessionData.session.access_token
          },
          body: JSON.stringify({
            provider: "web_push",
            platform: "web",
            push_token: JSON.stringify(subscription),
            push_consent: true,
            device_label: "متصفح الويب"
          })
        });
        const result = await response.json().catch(() => ({}));
        if (!response.ok) throw new Error(result.error || "تعذر تسجيل الجهاز على الخادم.");
        say("تم تسجيل هذا المتصفح بنجاح. الخطوة التالية اختبار وصول إشعار تجريبي.");
      } catch (error) {
        say(error.message || "تعذر تفعيل إشعارات الهاتف.", true);
      } finally {
        button.disabled = false;
      }
    });
    return true;
  }

  if (!mount()) {
    const observer = new MutationObserver(() => {
      if (mount()) observer.disconnect();
    });
    observer.observe(document.documentElement, { childList: true, subtree: true });
    window.setTimeout(() => observer.disconnect(), 15000);
  }
})();
