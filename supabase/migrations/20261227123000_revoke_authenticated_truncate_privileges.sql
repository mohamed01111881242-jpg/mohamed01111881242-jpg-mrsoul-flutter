-- RLS does not constrain TRUNCATE. Remove this table-wide privilege from API roles.
-- Also harden future public tables created by either project migration owner.

revoke truncate on all tables in schema public from anon, authenticated;

alter default privileges for role postgres in schema public
  revoke truncate on tables from anon, authenticated;

alter default privileges for role supabase_admin in schema public
  revoke truncate on tables from anon, authenticated;
