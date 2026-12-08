create or replace function public.get_transcript_verification(p_code text)
returns json
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_result json;
begin
  select json_build_object(
    'verification_code', t.verification_code,
    'issued_at', t.issued_at,
    'notes', t.notes,
    'student_id_number', s.student_id_number,
    'student_name', u.full_name,
    'program', s.program
  )
  into v_result
  from public.transcripts t
  join public.students s on s.id = t.student_id
  join public.users u on u.id = s.user_id
  where t.verification_code = p_code
  limit 1;

  return v_result;
end;
$$;

grant execute on function public.get_transcript_verification(text) to anonymous, authenticated;
