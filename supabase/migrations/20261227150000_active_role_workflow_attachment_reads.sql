-- Attachment metadata must follow the viewer's current active role and party relationship.
-- Do not grant access merely because the current user originally uploaded the file.
drop policy if exists workflow_attachments_read_participants on public.workflow_attachments;

create policy workflow_attachments_read_participants
on public.workflow_attachments
for select to authenticated
using (
  private.is_active_admin()
  or (
    record_type = 'appointment'
    and exists (
      select 1
      from public.appointments a
      join public.profiles me on me.user_id = (select auth.uid()) and me.is_active = true
      where a.id = record_id
        and (
          (a.patient_id = me.id and me.role = 'patient'::public.account_role)
          or (a.doctor_id = me.id and me.role = 'doctor'::public.account_role)
        )
    )
  )
  or (
    record_type = 'prescription'
    and exists (
      select 1
      from public.prescriptions p
      join public.profiles me on me.user_id = (select auth.uid()) and me.is_active = true
      where p.id = record_id
        and (
          (p.patient_id = me.id and me.role = 'patient'::public.account_role)
          or (p.doctor_id = me.id and me.role = 'doctor'::public.account_role)
        )
    )
  )
  or (
    record_type = 'pharmacy_order'
    and exists (
      select 1
      from public.pharmacy_orders o
      join public.profiles me on me.user_id = (select auth.uid()) and me.is_active = true
      where o.id = record_id
        and (
          (o.patient_id = me.id and me.role = 'patient'::public.account_role)
          or (
            me.role = 'pharmacy'::public.account_role
            and exists (
              select 1
              from public.pharmacy_quotes q
              join public.pharmacies ph on ph.id = q.pharmacy_id
              where q.order_id = o.id and ph.profile_id = me.id
            )
          )
        )
    )
  )
  or (
    record_type = 'pharmacy_quote'
    and exists (
      select 1
      from public.pharmacy_quotes q
      join public.pharmacy_orders o on o.id = q.order_id
      join public.pharmacies ph on ph.id = q.pharmacy_id
      join public.profiles me on me.user_id = (select auth.uid()) and me.is_active = true
      where q.id = record_id
        and (
          (o.patient_id = me.id and me.role = 'patient'::public.account_role)
          or (ph.profile_id = me.id and me.role = 'pharmacy'::public.account_role)
        )
    )
  )
  or (
    record_type = 'delivery_job'
    and exists (
      select 1
      from public.delivery_jobs j
      join public.pharmacy_orders o on o.id = j.order_id
      join public.profiles me on me.user_id = (select auth.uid()) and me.is_active = true
      where j.id = record_id
        and (
          (o.patient_id = me.id and me.role = 'patient'::public.account_role)
          or (j.courier_profile_id = me.id and me.role = 'courier'::public.account_role)
        )
    )
  )
);
