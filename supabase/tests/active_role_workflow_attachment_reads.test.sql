-- Regression: workflow attachment reads must require active current roles and party links.
do $$
declare
  v_qual text;
  v_rls boolean;
begin
  select c.relrowsecurity into v_rls
  from pg_class c join pg_namespace n on n.oid = c.relnamespace
  where n.nspname = 'public' and c.relname = 'workflow_attachments';
  if coalesce(v_rls, false) = false then
    raise exception 'RLS must remain enabled on workflow_attachments.';
  end if;

  select qual into v_qual
  from pg_policies
  where schemaname = 'public'
    and tablename = 'workflow_attachments'
    and policyname = 'workflow_attachments_read_participants';

  if v_qual is null
     or v_qual not ilike '%auth.uid%'
     or v_qual not ilike '%is_active%'
     or v_qual not ilike '%patient%'
     or v_qual not ilike '%doctor%'
     or v_qual not ilike '%pharmacy%'
     or v_qual not ilike '%courier%'
     or v_qual not ilike '%is_active_admin%' then
    raise exception 'Attachment reads must require active, correctly-typed related parties or an active admin.';
  end if;

  if v_qual ilike '%uploaded_by%' then
    raise exception 'Uploader identity must not independently grant attachment read access.';
  end if;
end;
$$;
