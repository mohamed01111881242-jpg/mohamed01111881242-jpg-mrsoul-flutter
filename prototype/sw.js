const CACHE_NAME = "mawedak-pwa-shell-v1";
const SHELL_URLS = [
  "/prototype/offline.html",
  "/prototype/manifest.webmanifest",
  "/prototype/icon.svg"
];

self.addEventListener("install", event => {
  event.waitUntil(
    caches.open(CACHE_NAME)
      .then(cache => cache.addAll(SHELL_URLS))
      .then(() => self.skipWaiting())
  );
});

self.addEventListener("activate", event => {
  event.waitUntil(
    caches.keys()
      .then(keys => Promise.all(keys.filter(key => key.startsWith("mawedak-pwa-shell-") && key !== CACHE_NAME).map(key => caches.delete(key))))
      .then(() => self.clients.claim())
  );
});

self.addEventListener("fetch", event => {
  const request = event.request;
  if (request.method !== "GET" || request.mode !== "navigate") return;

  const url = new URL(request.url);
  if (url.origin !== self.location.origin || !url.pathname.startsWith("/prototype/")) return;

  event.respondWith(
    fetch(request).catch(async () => {
      const cached = await caches.match("/prototype/offline.html");
      return cached || new Response("غير متصل بالإنترنت", {
        status: 503,
        headers: { "Content-Type": "text/plain; charset=utf-8" }
      });
    })
  );
});
