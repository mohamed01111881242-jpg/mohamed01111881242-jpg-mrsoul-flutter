(() => {
  if (!("serviceWorker" in navigator) || location.protocol !== "https:") return;

  window.addEventListener("load", () => {
    navigator.serviceWorker.register("/prototype/sw.js", { scope: "/prototype/" }).catch(() => {});
  });

  let installPrompt = null;
  window.addEventListener("beforeinstallprompt", event => {
    event.preventDefault();
    installPrompt = event;
    if (document.getElementById("mawedak-install-button")) return;

    const button = document.createElement("button");
    button.id = "mawedak-install-button";
    button.type = "button";
    button.textContent = "تثبيت موعدك فارما";
    button.setAttribute("aria-label", "تثبيت موعدك فارما على الجهاز");
    button.style.cssText = "position:fixed;z-index:9999;bottom:16px;left:16px;border:0;border-radius:999px;padding:11px 16px;background:#087f83;color:#fff;font:14px Tahoma,Arial;box-shadow:0 4px 16px #12324730;cursor:pointer";
    button.addEventListener("click", async () => {
      if (!installPrompt) return;
      installPrompt.prompt();
      await installPrompt.userChoice;
      installPrompt = null;
      button.remove();
    });
    document.body.appendChild(button);
  });

  window.addEventListener("appinstalled", () => {
    document.getElementById("mawedak-install-button")?.remove();
    installPrompt = null;
  });
})();
