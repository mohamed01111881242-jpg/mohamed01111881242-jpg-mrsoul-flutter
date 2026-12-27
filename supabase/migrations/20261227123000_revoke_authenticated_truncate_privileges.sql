-- RLS does not constrain TRUNCATE. Remove this table-wide privilege from API roles.
-- Current public tables and migrations are owned by postgres in this project.
-- supabase_admin defaults are handled by the separately privileged manual script:
-- supabase/manual/20261227_revoke_supabase_admin_default_truncate.sql

revoke truncate on all tables in schema public from anon, authenticated;

alter default privileges for role postgres in schema public
  revoke truncate on tables from anon, authenticated;
