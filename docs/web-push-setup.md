# Web Push setup — Mawa3edak Pharma

The browser-side Web Push registration flow is implemented but deliberately remains inactive until the VAPID public key and server sender are configured.

## Required configuration

1. Generate a VAPID key pair using a trusted local Web Push tooling workflow.
2. Set the **public** key in the deployed prototype before the notification UI loads:
   `window.MAWEDAK_WEB_PUSH_VAPID_PUBLIC_KEY = "<VAPID_PUBLIC_KEY>";`
3. Store the VAPID **private** key and subject/contact value only as Supabase Edge Function secrets. Never commit them or expose them to browser code.
4. Implement/deploy a server-side sender that:
   - reads pending notifications and active `web_push` subscriptions;
   - sends RFC 8291/8292 Web Push messages using the VAPID private key;
   - removes subscriptions only on definitive 404/410 responses;
   - uses generic, privacy-safe notification text (no diagnosis, prescription, or patient details);
   - respects `push_enabled`, event preferences, quiet hours, and deduplication.
5. Test with a consenting test account on HTTPS. Verify foreground, background, closed-tab behavior and revoke/unsubscribe behavior.

## Current scope

- `notification-sw.js` displays generic push notifications and opens the prototype on click.
- `notification-push.js` requests permission only after an explicit user click, creates a browser subscription, and sends it to the authenticated `register-notification-device` Edge Function.
- Device registration does **not** send pushes. The server sender and VAPID secrets are still required.
- Browser notification support varies by browser/OS. iOS web push requires an installed web app on supported iOS versions.
