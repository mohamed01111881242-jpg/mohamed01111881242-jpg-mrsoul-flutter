# Web Push sender — deployment checklist

The sender function is deployed in production, but it remains non-operational until its secrets are configured and the scheduler is installed.

## Required Supabase secrets
- `PUSH_WORKER_SECRET`: long random value used only by the scheduler to authorize POST requests.
- `VAPID_PUBLIC_KEY`: public VAPID key matching the private key.
- `VAPID_PRIVATE_KEY`: private VAPID key. Never commit it or put it in browser code.
- `VAPID_SUBJECT`: contact URI such as `mailto:ops@example.com`.
Supabase also provides `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` to Edge Functions.

## Deployment order
1. Confirm `pg_cron` and Supabase Vault are available, then enable `pg_net` in the `extensions` schema if it is not already installed (`create extension if not exists pg_net with schema extensions;`). The hosted project has `pg_cron` and Vault enabled; `pg_net` was enabled in the current production setup.
2. Apply the migration that creates `notification_push_deliveries`.
3. Set the secrets above through the Supabase secrets manager.
4. Keep the committed `supabase/config.toml` setting for this function: `verify_jwt = false`. The function authenticates every request itself using the high-entropy `x-push-worker-secret` header and rejects missing or incorrect values. Do not remove this check or expose the secret in browser code.
5. Store the function URL and worker secret in Supabase Vault (not in migrations or Git):
   ```sql
   select vault.create_secret(
     'https://YOUR_PROJECT_REF.supabase.co/functions/v1/send-web-push',
     'mawedak_push_function_url'
   );
   select vault.create_secret(
     'PASTE_A_NEW_RANDOM_WORKER_SECRET_HERE',
     'mawedak_push_worker_secret'
   );
   ```
6. After the migration and secrets are configured, schedule a trusted server-side invocation with pg_cron/pg_net:
   ```sql
   select cron.schedule(
     'mawedak-web-push-every-minute',
     '* * * * *',
     $
     select net.http_post(
       url := (select decrypted_secret from vault.decrypted_secrets where name = 'mawedak_push_function_url'),
       headers := jsonb_build_object(
         'Content-Type', 'application/json',
         'x-push-worker-secret', (select decrypted_secret from vault.decrypted_secrets where name = 'mawedak_push_worker_secret')
       ),
       body := '{}'::jsonb
     );
     $
   );
   ```
   Vault is used so the secret is not committed to source control. As with Supabase's scheduled-function pattern, the decrypted header value exists briefly in the pg_net request queue until the request is sent.
7. Verify delivery using a consenting test browser and a generic test notification. Check invalid subscriptions are deactivated and retries are bounded.

The payload intentionally contains no patient, appointment, doctor, pharmacy, or prescription details. Push is currently for `web_push` devices only; native FCM requires a separate sender.
