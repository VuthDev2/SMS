create or replace function public.notify_staff_on_leave_submission(p_leave_id uuid)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_student_name text;
  v_leave_type text;
  v_start_date date;
  v_end_date date;
  v_staff_id uuid;
begin
  select
    coalesce(u.full_name, 'A student'),
    l.leave_type,
    l.date_from,
    l.date_to
  into v_student_name, v_leave_type, v_start_date, v_end_date
  from public.leave_requests l
  join public.students s on s.id = l.student_id
  join public.users u on u.id = s.user_id
  where l.id = p_leave_id;

  if v_student_name is null then
    return;
  end if;

  for v_staff_id in
    select id from public.users where role in ('STAFF', 'HOD', 'ADMIN') and is_active = true
  loop
    insert into public.notifications (user_id, title, message)
    values (
      v_staff_id,
      'New leave request',
      v_student_name || ' submitted a ' || v_leave_type || ' leave request (' || v_start_date || ' to ' || v_end_date || ').'
    );
  end loop;
end;
$$;

grant execute on function public.notify_staff_on_leave_submission(uuid) to authenticated;