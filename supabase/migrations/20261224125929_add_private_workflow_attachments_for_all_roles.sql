
create table if not exists public.workflow_attachments (
  id uuid primary key default gen_random_uuid(),
  record_type text not null check (record_type in ('appointment','prescription','pharmacy_order','pharmacy_quote','delivery_job')),
  record_id uuid not null,
  uploaded_by uuid not null references public.profiles(id),
  attachment_kind text not null default 'note' check (attachment_kind in ('photo','document','note')),
  file_path text,
  mime_type text,
  content_text text,
  created_at timestamptz not null default now(),
  constraint workflow_attachments_content_check check (
    nullif(trim(coalesce(content_text,'')), '') is not null or nullif(trim(coalesce(file_path,'')), '') is not null
  ),
  constraint workflow_attachments_path_check check (
    file_path is null or file_path like uploaded_by::text || '/%'
  )
);
create index if not exists workflow_attachments_record_idx
  on public.workflow_attachments(record_type, record_id, created_at desc);
create index if not exists workflow_attachments_uploader_idx
  on public.workflow_attachments(uploaded_by, created_at desc);
alter table public.workflow_attachments enable row level security;

drop policy if exists workflow_attachments_read_participants on public.workflow_attachments;
create policy workflow_attachments_read_participants on public.workflow_attachments
for select to authenticated using (
  exists (
    select 1 from public.profiles me
    where me.id = workflow_attachments.uploaded_by
      and me.user_id = (select auth.uid()) and me.is_active = true
  )
  or exists (
    select 1 from public.profiles me
    where me.user_id = (select auth.uid()) and me.role = 'admin'::public.account_role and me.is_active = true
  )
  or (
    record_type = 'appointment' and exists (
      select 1 from public.appointments a join public.profiles me
        on me.user_id = (select auth.uid()) and me.is_active = true
      where a.id = record_id and (a.patient_id = me.id or a.doctor_id = me.id)
    )
  )
  or (
    record_type = 'prescription' and exists (
      select 1 from public.prescriptions p join public.profiles me
        on me.user_id = (select auth.uid()) and me.is_active = true
      where p.id = record_id and (p.patient_id = me.id or p.doctor_id = me.id)
    )
  )
  or (
    record_type = 'pharmacy_order' and exists (
      select 1 from public.pharmacy_orders o join public.profiles me
        on me.user_id = (select auth.uid()) and me.is_active = true
      where o.id = record_id and (
        o.patient_id = me.id or exists (
          select 1 from public.pharmacy_quotes q join public.pharmacies ph on ph.id=q.pharmacy_id
          where q.order_id=o.id and ph.profile_id=me.id
        )
      )
    )
  )
  or (
    record_type = 'pharmacy_quote' and exists (
      select 1 from public.pharmacy_quotes q
      join public.pharmacy_orders o on o.id=q.order_id
      join public.profiles me on me.user_id=(select auth.uid()) and me.is_active=true
      join public.pharmacies ph on ph.id=q.pharmacy_id
      where q.id=record_id and (o.patient_id=me.id or ph.profile_id=me.id)
    )
  )
  or (
    record_type = 'delivery_job' and exists (
      select 1 from public.delivery_jobs j
      join public.pharmacy_orders o on o.id=j.order_id
      join public.profiles me on me.user_id=(select auth.uid()) and me.is_active=true
      where j.id=record_id and (j.courier_profile_id=me.id or o.patient_id=me.id)
    )
  )
);

drop policy if exists workflow_attachments_insert_self_participant on public.workflow_attachments;
create policy workflow_attachments_insert_self_participant on public.workflow_attachments
for insert to authenticated with check (
  exists (
    select 1 from public.profiles me
    where me.id = workflow_attachments.uploaded_by
      and me.user_id = (select auth.uid()) and me.is_active = true
      and (
        (record_type='appointment' and me.role in ('patient','doctor') and exists (
          select 1 from public.appointments a where a.id=record_id and (a.patient_id=me.id or a.doctor_id=me.id)
        ))
        or (record_type='prescription' and me.role in ('patient','doctor') and exists (
          select 1 from public.prescriptions p where p.id=record_id and (p.patient_id=me.id or p.doctor_id=me.id)
        ))
        or (record_type='pharmacy_order' and me.role in ('patient','pharmacy') and exists (
          select 1 from public.pharmacy_orders o where o.id=record_id and (
            o.patient_id=me.id or exists (select 1 from public.pharmacy_quotes q join public.pharmacies ph on ph.id=q.pharmacy_id where q.order_id=o.id and ph.profile_id=me.id)
          )
        ))
        or (record_type='pharmacy_quote' and me.role in ('patient','pharmacy') and exists (
          select 1 from public.pharmacy_quotes q join public.pharmacy_orders o on o.id=q.order_id
          join public.pharmacies ph on ph.id=q.pharmacy_id
          where q.id=record_id and (o.patient_id=me.id or ph.profile_id=me.id)
        ))
        or (record_type='delivery_job' and me.role in ('patient','courier') and exists (
          select 1 from public.delivery_jobs j join public.pharmacy_orders o on o.id=j.order_id
          where j.id=record_id and (j.courier_profile_id=me.id or o.patient_id=me.id)
        ))
      )
  )
);

insert into storage.buckets (id,name,public,file_size_limit,allowed_mime_types)
values ('mawedak-private-files','mawedak-private-files',false,10485760,
  array['image/jpeg','image/png','image/webp','application/pdf'])
on conflict (id) do update set public=false,file_size_limit=10485760,
  allowed_mime_types=array['image/jpeg','image/png','image/webp','application/pdf'];

drop policy if exists mawedak_private_upload_own_folder on storage.objects;
create policy mawedak_private_upload_own_folder on storage.objects
for insert to authenticated with check (
  bucket_id='mawedak-private-files'
  and (storage.foldername(name))[1]=(select auth.uid()::text)
);
drop policy if exists mawedak_private_read_own_files on storage.objects;
create policy mawedak_private_read_own_files on storage.objects
for select to authenticated using (
  bucket_id='mawedak-private-files'
  and owner_id=(select auth.uid()::text)
);
