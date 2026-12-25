\set ON_ERROR_STOP on
set role authenticated;
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000002',false);
select set_config('request.jwt.claims','{"sub":"10000000-0000-4000-8000-000000000002","email":"other@example.test","role":"authenticated"}',false);
do $$ begin if (select count(*) from public.partner_provisioning_events) <> 0 then raise exception 'Non-admin can read audit events'; end if; end $$;
