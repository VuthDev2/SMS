insert into public.degree_requirements (program, course_code, course_name, credits, required)
values
  ('Computer Science', 'CS101', 'Introduction to Programming', 3, true),
  ('Computer Science', 'CS201', 'Data Structures', 3, true),
  ('Computer Science', 'CS301', 'Database Systems', 3, true),
  ('Computer Science', 'CS401', 'Software Engineering', 3, true)
on conflict (program, course_code) do nothing;

create or replace function public.set_registration_period_active(
  p_period_id uuid,
  p_is_active boolean
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if coalesce(public.current_app_role(), '') not in ('ADMIN', 'STAFF', 'HOD') then
    raise exception 'Only staff can manage registration periods';
  end if;

  perform pg_advisory_xact_lock(hashtext('registration_period_activation')::bigint);

  if p_is_active then
    update public.registration_periods set is_active = false where is_active;
  end if;

  update public.registration_periods
  set is_active = p_is_active
  where id = p_period_id;

  if not found then
    raise exception 'Registration period was not found';
  end if;
end;
$$;

revoke all on function public.set_registration_period_active(uuid, boolean) from public;
grant execute on function public.set_registration_period_active(uuid, boolean) to authenticated;

create or replace function public.manage_class_schedule(
  p_schedule_id uuid,
  p_class_id uuid,
  p_schedule_date date,
  p_time_start time,
  p_time_end time,
  p_room text
)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_schedule_id uuid;
  v_role text := public.current_app_role();
  v_existing_class_id uuid;
  v_room text := nullif(btrim(p_room), '');
begin
  if coalesce(v_role, '') not in ('ADMIN', 'STAFF', 'HOD', 'LECTURER') then
    raise exception 'Only staff and lecturers can manage class schedules';
  end if;
  if p_class_id is null or p_schedule_date is null or p_time_start is null
    or p_time_end is null or p_time_end <= p_time_start then
    raise exception 'Enter a class, date, and valid start and end times';
  end if;
  if v_role = 'LECTURER' and not public.is_lecturer_of_class(p_class_id) then
    raise exception 'Lecturers can only schedule their own classes';
  end if;

  if p_schedule_id is not null then
    select class_id into v_existing_class_id
    from public.class_schedule
    where id = p_schedule_id;
    if not found then
      raise exception 'Class schedule was not found';
    end if;
    if v_role = 'LECTURER' and not public.is_lecturer_of_class(v_existing_class_id) then
      raise exception 'Lecturers can only edit their own class schedules';
    end if;
  end if;

  perform pg_advisory_xact_lock(
    hashtext(p_schedule_date::text)::bigint
  );

  if exists (
    select 1
    from public.class_schedule existing
    where existing.schedule_date = p_schedule_date
      and existing.id is distinct from p_schedule_id
      and (
        existing.class_id = p_class_id
        or (
          v_room is not null
          and lower(coalesce(existing.room, '')) = lower(v_room)
          and existing.time_start < p_time_end
          and p_time_start < existing.time_end
        )
      )
  ) then
    raise exception 'Schedule conflict: this class or room is already booked at that time';
  end if;

  if p_schedule_id is null then
    insert into public.class_schedule (class_id, schedule_date, time_start, time_end, room)
    values (p_class_id, p_schedule_date, p_time_start, p_time_end, v_room)
    returning id into v_schedule_id;
  else
    update public.class_schedule
    set class_id = p_class_id,
        schedule_date = p_schedule_date,
        time_start = p_time_start,
        time_end = p_time_end,
        room = v_room
    where id = p_schedule_id
    returning id into v_schedule_id;
  end if;

  return v_schedule_id;
end;
$$;

revoke all on function public.manage_class_schedule(uuid, uuid, date, time, time, text) from public;
grant execute on function public.manage_class_schedule(uuid, uuid, date, time, time, text) to authenticated;

create or replace function public.notify_student_request_status_change()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_user_id uuid;
begin
  if old.status is not distinct from new.status then
    return new;
  end if;

  select user_id into v_user_id
  from public.students
  where id = new.student_id;

  if v_user_id is not null then
    insert into public.notifications (user_id, title, message)
    values (
      v_user_id,
      'Request status updated',
      'Your ' || new.request_type || ' request is now ' || new.status
        || case when nullif(btrim(new.resolution), '') is null then '.' else ': ' || new.resolution end
    );
  end if;

  return new;
end;
$$;

drop trigger if exists student_request_status_notification on public.student_requests;
create trigger student_request_status_notification
  after update of status on public.student_requests
  for each row execute function public.notify_student_request_status_change();

revoke all on function public.notify_student_request_status_change() from public;
