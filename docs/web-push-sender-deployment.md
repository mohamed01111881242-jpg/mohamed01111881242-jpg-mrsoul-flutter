# Web Push sender — deployment checklist

The sender and device-registration functions are deployed, but delivery is not considered operational until the VAPID pair is verified, a real browser is registered, a test notification is received, and the scheduler is installed after acceptance.

## Required Supabase secrets
- `PUSH_WORKER_SECRET`: long random value used only by the scheduler to authorize POST requests.
- `VAPID_PUBLIC_KEY`: public VAPID key matching the private key.
- `VAPID_PRIVATE_KEY`: private VAPID key. Never commit it or put it in browser code.
- `VAPID_SUBJECT`: contact URI such as `mailto:ops@example.com`.
Supabase also provides `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` to Edge Functions.

## Public-key bootstrap
The browser must not contain the private VAPID key. The `get-web-push-config` Edge Function returns only `VAPID_PUBLIC_KEY`; it validates that the value is present and has the expected base64url form. The endpoint is intentionally public because a VAPID public key is not a secret. The private key remains available only to `send-web-push` inside the Edge Function environment.

## Deployment order
1. Deploy `get-web-push-config` and `register-notification-device`; keep JWT verification disabled only for the public-key endpoint and enabled for device registration.
2. Confirm `pg_cron`, Vault, and `pg_net` are available.
3. Set the four secrets above through the Supabase secrets manager. Never commit them to Git.
4. Confirm the public and private VAPID values came from the same generation and are not identical. Use `VAPID_SUBJECT=mailto:valid-contact@example.com` with no spaces or angle brackets.
5. Open the site over HTTPS, sign in to a synthetic test account, and explicitly opt in on a supported browser. Verify one active device row is created for that profile.
6. Send one generic test notification and verify receipt on the actual device. Confirm the delivery row is marked sent and that expired subscriptions are disabled.
7. Only after successful receipt, store the function URL and worker secret in Supabase Vault and add the one-minute scheduler. Do not schedule before the end-to-end push test passes.

## Scheduler SQL template — do not run until acceptance
Store secrets in Vault, not in migrations or Git:
```sql
select vault.create_secret(
  'https://YOUR_PROJECT_REF.supabase.co/functions/v1/send-web-push',
  'mawedak_push_function_url'
);
select vault.create_secret(
  'YOUR_RANDOM_WORKER_SECRET',
  'mawedak_push_worker_secret'
);
```

Then schedule the trusted server-side invocation:
```sql
select cron.schedule(
  'mawedak-web-push-every-minute',
  '* * * * *',
  $job$
  select net.http_post(
    url := (select decrypted_secret from vault.decrypted_secrets where name = 'mawedak_push_function_url'),
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-push-worker-secret', (select decrypted_secret from vault.decrypted_secrets where name = 'mawedak_push_worker_secret')
    ),
    body := '{}'::jsonb
  );
  $job$
);
```

The push payload intentionally contains no patient, appointment, doctor, pharmacy, or prescription details. Push currently supports `web_push` devices only; native FCM requires a separate sender.
