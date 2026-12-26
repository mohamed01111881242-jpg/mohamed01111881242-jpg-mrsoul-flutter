# Android Push Notification Readiness — Mawaedak Pharma

Status: **not implemented / not verified** (2026-12-26)

## Current behavior verified from source
- `prototype/shared/media-notifications.js` queries the authenticated user's `notifications` rows when the panel is opened and when the notifications tab is selected.
- The panel supports manual read-state updates.
- No Realtime subscription, Android push registration, FCM/APNs token lifecycle, notification channel setup, native background handler, foreground service, or sound/vibration scheduling is implemented in this file.
- Therefore the current feature is in-app notification history only. It must not be described as push, background, or audible notification delivery.

## Required implementation before claiming background alerts
1. Select and approve a push provider/project (normally Firebase Cloud Messaging for Android); confirm account ownership and any terms/costs.
2. Add the Capacitor push-notifications native dependency at a pinned compatible version and configure the Android Firebase application for each of the four package IDs:
   - `com.mawaedak.pharma.patient`
   - `com.mawaedak.pharma.doctor`
   - `com.mawaedak.pharma.pharmacy`
   - `com.mawaedak.pharma.courier`
3. Obtain the correct Firebase Android configuration files from the owner-controlled Firebase project. Never fabricate them, commit service-account credentials, or expose server credentials in the app.
4. Create a server-side device-token registry keyed by Auth user, app role/package, device, and token; support token rotation, logout/revocation, inactive users, and duplicate devices.
5. Send pushes only from a trusted server/Edge Function after checking the event recipient and active role. Never allow clients to choose arbitrary recipients or send arbitrary payloads.
6. Keep payloads privacy-safe: no patient name, diagnosis, prescription item, address, GPS coordinate, or sensitive clinical content on the lock screen. Use a generic alert and fetch details after authenticated app opening.
7. Add Android notification channels with user-controlled sound/vibration settings. Do not promise continuous background sound: Android Doze, battery restrictions, channel settings, OS permissions, and user mute settings affect delivery. A foreground service requires a separate justified design and policy review; do not add one merely to force sound.
8. Handle permission denial, Android 13+ notification permission, token refresh, offline devices, expired sessions, uninstall/reinstall, app upgrade, and delivery retries.
9. Test on physical Android devices for all four package IDs: foreground, background, terminated app, denied permission, muted channel, battery saver/Doze, token rotation, logout, inactive account, and wrong-role recipient denial.
10. Save sanitized evidence with app build SHA, Android version/device, role, test event, expected/actual result, and provider delivery result.

## Release gate
Do not mark background push/audio complete until server-side recipient authorization, token lifecycle, privacy-safe payloads, all four app configurations, and physical-device tests pass. The in-app notification panel remains useful independently and must continue to work if push is unavailable.
