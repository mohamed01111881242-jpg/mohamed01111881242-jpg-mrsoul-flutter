-- Run the protected web-push worker once per minute.
-- The worker secret must be stored in Supabase Vault as
-- "mawedak_push_worker_secret" before this job is scheduled.
-- No secret value is embedded in this migration or in cron.job.command.

create extension if not exists pg_cron with schema pg_catalog;
create extension if not exists pg_net with schema extensions;

do $$
declare
  worker_secret text;
begin
  select decrypted_secret
    into worker_secret
  from vault.decrypted_secrets
  where name = 'mawedak_push_worker_secret'
  limit 1;

  if worker_secret is null or length(worker_secret) < 32 then
    raise notice 'Mawaedak Push worker not scheduled: add a strong mawedak_push_worker_secret to Supabase Vault, then rerun the scheduling migration.';
    return;
  end if;

  perform cron.unschedule(jobid)
  from cron.job
  where jobname = 'mawedak-send-web-push';

  perform cron.schedule(
    'mawedak-send-web-push',
    '* * * * *',
    $job$
      select net.http_post(
        url := 'https://fsyfuscyctoblubatcxe.supabase.co/functions/v1/send-web-push',
        headers := jsonb_build_object(
          'Content-Type', 'application/json',
          'x-push-worker-secret',
          (select decrypted_secret
             from vault.decrypted_secrets
            where name = 'mawedak_push_worker_secret'
            limit 1)
        ),
        body := '{}'::jsonb,
        timeout_milliseconds := 10000
      );
    $job$
  );
end
$$;
