-- Private medical files must be readable by current workflow participants,
-- not merely by whoever originally uploaded them. workflow_attachments RLS
-- is the source of truth for active role + record relationship.
drop policy if exists mawedak_private_read_own_files on storage.objects;
drop policy if exists mawedak_private_read_shared_attachments on storage.objects;

create policy mawedak_private_read_shared_attachments
on storage.objects
for select
to authenticated
using (
  bucket_id = 'mawedak-private-files'
  and exists (
    select 1
    from public.workflow_attachments a
    where a.file_path = objects.name
  )
);
