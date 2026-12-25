-- Run after migrations in a disposable test project or transaction.
-- These checks deliberately use a caller with no doctor profile.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000000', true);
select set_config('request.jwt.claim.role', 'authenticated', true);

do $$
begin
  begin
    perform * from public.doctor_issue_prescription(
      '00000000-0000-0000-0000-000000000000'::uuid,
      null, null, null, '[{"medicine_name":"Test"}]'::jsonb
    );
    raise exception 'FAIL: non-doctor was allowed to issue a prescription';
  exception when others then
    if sqlerrm = 'FAIL: non-doctor was allowed to issue a prescription' then
      raise;
    end if;
    if sqlerrm not like '%حساب طبيب نشط%' then
      raise exception 'Unexpected rejection: %', sqlerrm;
    end if;
  end;
end $$;

do $$
begin
  begin
    insert into public.prescriptions(appointment_id, patient_id, doctor_id, status, issued_at)
    values (
      '00000000-0000-0000-0000-000000000001'::uuid,
      '00000000-0000-0000-0000-000000000002'::uuid,
      '00000000-0000-0000-0000-000000000003'::uuid,
      'issued', now()
    );
    raise exception 'FAIL: direct prescription insert was allowed';
  exception when insufficient_privilege then
    null;
  end;
end $$;
rollback;
