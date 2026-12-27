/* Mawa3edak Pharma Web Push service worker.
 * Handles only generic push payloads; never place patient or prescription details in push text.
 */
self.addEventListener("push", event => {
  let payload = {};
  try { payload = event.data ? event.data.json() : {}; }
  catch (_) { payload = { body: event.data ? event.data.text() : "" }; }

  const title = String(payload.title || "موعدك فارما").slice(0, 80);
  const options = {
    body: String(payload.body || "لديك إشعار جديد. افتح المنصة لمعرفة التفاصيل.").slice(0, 180),
    icon: "/prototype/assets/icon-192.png",
    badge: "/prototype/assets/badge-72.png",
    tag: String(payload.tag || "mawedak-general"),
    renotify: false,
    data: { url: "/prototype/" }
  };
  event.waitUntil(self.registration.showNotification(title, options));
});

self.addEventListener("notificationclick", event => {
  event.notification.close();
  const target = new URL(event.notification.data?.url || "/prototype/", self.location.origin).href;
  event.waitUntil((async () => {
    const windows = await self.clients.matchAll({ type: "window", includeUncontrolled: true });
    for (const client of windows) {
      if (client.url.startsWith(self.location.origin + "/prototype/") && "focus" in client) {
        await client.focus();
        if ("navigate" in client) await client.navigate(target);
        return;
      }
    }
    if (self.clients.openWindow) await self.clients.openWindow(target);
  })());
});
