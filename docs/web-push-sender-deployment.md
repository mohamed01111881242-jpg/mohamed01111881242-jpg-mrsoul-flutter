# Web Push sender — deployment checklist

This sender is intentionally not enabled in production until its database migration and secrets are configured.

## Required Supabase secrets
- `PUSH_WORKER_SECRET`: long random value used only by the scheduler to authorize POST requests.
- `VAPID_PUBLIC_KEY`: public VAPID key matching the private key.
- `VAPID_PRIVATE_KEY`: private VAPID key. Never commit it or put it in browser code.
- `VAPID_SUBJECT`: contact URI such as `mailto:ops@example.com`.
Supabase also provides `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` to Edge Functions.

## Deployment order
1. Apply the migration that creates `notification_push_deliveries`.
2. Set the secrets above through the Supabase secrets manager.
3. Deploy `send-web-push` with JWT verification enabled; the function additionally requires `x-push-worker-secret`.
4. Configure a trusted scheduler to POST to the function URL with that header. Do not expose the worker secret in browser code.
5. Verify delivery using a consenting test browser and a generic test notification. Check invalid subscriptions are deactivated and retries are bounded.

The payload intentionally contains no patient, appointment, doctor, pharmacy, or prescription details. Push is currently for `web_push` devices only; native FCM requires a separate sender.
