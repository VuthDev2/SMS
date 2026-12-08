create extension if not exists pgcrypto;

create table public.users (
  id uuid primary key,
  email text not null,
  full_name text not null default '',
  role text not null default 'STUDENT'
    check (role in ('STUDENT', 'LECTURER', 'STAFF', 'ADMISSION_STAFF', 'HOD', 'ADMIN')),
  department text,
  phone text,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create unique index users_email_lower_idx on public.users (lower(email));

create table public.students (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references public.users(id) on delete cascade,
  student_id_number text unique,
  program text,
  year_level integer check (year_level is null or year_level > 0),
  status text not null default 'ACTIVE',
  created_at timestamptz not null default now()
);

create table public.lecturers (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references public.users(id) on delete cascade,
  department text,
  created_at timestamptz not null default now()
);

create table public.classes (
  id uuid primary key default gen_random_uuid(),
  course_code text not null,
  course_name text not null,
  semester text not null,
  capacity integer not null default 40 check (capacity > 0),
  lecturer_id uuid references public.lecturers(id) on delete set null,
  created_at timestamptz not null default now(),
  unique (course_code, semester)
);

create table public.class_schedule (
  id uuid primary key default gen_random_uuid(),
  class_id uuid not null references public.classes(id) on delete cascade,
  schedule_date date not null,
  time_start time not null,
  time_end time not null,
  room text,
  created_at timestamptz not null default now(),
  check (time_end > time_start),
  unique (class_id, schedule_date)
);

create table public.class_enrollments (
  id uuid primary key default gen_random_uuid(),
  class_id uuid not null references public.classes(id) on delete cascade,
  student_id uuid not null references public.students(id) on delete cascade,
  status text not null default 'ENROLLED'
    check (status in ('ENROLLED', 'DROPPED')),
  enrolled_at timestamptz not null default now(),
  unique (class_id, student_id)
);

create table public.attendance (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students(id) on delete cascade,
  class_schedule_id uuid not null references public.class_schedule(id) on delete cascade,
  status text not null check (status in ('PRESENT', 'ABSENT', 'LATE')),
  marked_by uuid not null references public.lecturers(id),
  marked_at timestamptz not null default now(),
  unique (student_id, class_schedule_id)
);

create table public.leave_requests (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students(id) on delete cascade,
  leave_type text not null
    check (leave_type in ('SICK', 'PERSONAL', 'EMERGENCY', 'MEDICAL', 'COMPASSIONATE')),
  reason text not null,
  date_from date not null,
  date_to date not null,
  status text not null default 'PENDING'
    check (status in ('PENDING', 'APPROVED', 'REJECTED', 'CANCELLED')),
  rejection_reason text,
  reviewed_by uuid references public.users(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (date_to >= date_from)
);

create table public.leave_attachments (
  id uuid primary key default gen_random_uuid(),
  leave_request_id uuid not null references public.leave_requests(id) on delete cascade,
  object_key text not null unique,
  file_type text not null,
  file_size bigint not null check (file_size > 0),
  uploaded_at timestamptz not null default now()
);

create table public.student_applications (
  id uuid primary key default gen_random_uuid(),
  applicant_name text not null,
  email text not null,
  phone text not null,
  date_of_birth date,
  program text not null,
  entry_term text not null,
  previous_school text,
  personal_statement text,
  status text not null default 'PENDING'
    check (status in ('PENDING', 'ACCEPTED', 'REJECTED')),
  review_notes text,
  reviewed_by uuid references public.users(id) on delete set null,
  reviewed_at timestamptz,
  submitted_at timestamptz not null default now()
);

create table public.course_grades (
  id uuid primary key default gen_random_uuid(),
  class_id uuid not null references public.classes(id) on delete cascade,
  student_id uuid not null references public.students(id) on delete cascade,
  score numeric(6, 2) not null check (score >= 0),
  max_score numeric(6, 2) not null check (max_score > 0 and score <= max_score),
  letter_grade text,
  comments text,
  entered_by uuid not null references public.users(id),
  updated_at timestamptz not null default now(),
  unique (class_id, student_id)
);

create table public.fee_invoices (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students(id) on delete cascade,
  description text not null,
  term text not null,
  amount numeric(12, 2) not null check (amount > 0),
  due_date date,
  created_by uuid not null references public.users(id),
  created_at timestamptz not null default now()
);

create table public.fee_payments (
  id uuid primary key default gen_random_uuid(),
  invoice_id uuid not null references public.fee_invoices(id) on delete cascade,
  amount numeric(12, 2) not null check (amount > 0),
  payment_method text not null default 'CASH',
  reference text,
  recorded_by uuid not null references public.users(id),
  paid_at timestamptz not null default now()
);

create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.users(id) on delete cascade,
  title text not null,
  message text not null,
  is_read boolean not null default false,
  created_at timestamptz not null default now()
);

create index students_program_idx on public.students (program);
create index class_enrollments_student_idx on public.class_enrollments (student_id);
create index class_enrollments_class_idx on public.class_enrollments (class_id);
create index attendance_schedule_idx on public.attendance (class_schedule_id);
create index leave_requests_status_created_idx on public.leave_requests (status, created_at desc);
create index student_applications_status_submitted_idx
  on public.student_applications (status, submitted_at desc);
create index course_grades_student_idx on public.course_grades (student_id);
create index fee_invoices_student_idx on public.fee_invoices (student_id, due_date);
create index fee_payments_invoice_idx on public.fee_payments (invoice_id);
create index notifications_user_created_idx on public.notifications (user_id, created_at desc);

create or replace function public.current_app_role()
returns text
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select role from public.users where id = auth.uid()
$$;

create or replace function public.is_lecturer_of_class(p_class_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1
    from public.classes c
    join public.lecturers l on l.id = c.lecturer_id
    where c.id = p_class_id and l.user_id = auth.uid()
  )
$$;

create or replace function public.is_lecturer_for_student(p_student_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1
    from public.class_enrollments e
    join public.classes c on c.id = e.class_id
    join public.lecturers l on l.id = c.lecturer_id
    where e.student_id = p_student_id
      and e.status = 'ENROLLED'
      and l.user_id = auth.uid()
  )
$$;

create or replace function public.can_view_user_profile(p_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1
    from public.students s
    join public.class_enrollments e on e.student_id = s.id and e.status = 'ENROLLED'
    join public.classes c on c.id = e.class_id
    join public.lecturers l on l.id = c.lecturer_id
    where s.user_id = p_user_id and l.user_id = auth.uid()
  )
$$;

create or replace function public.protect_user_role_change()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if new.role is distinct from old.role
    and auth.uid() is not null
    and public.current_app_role() is distinct from 'ADMIN' then
    raise exception 'Only administrators can change account roles';
  end if;
  return new;
end;
$$;

create trigger protect_user_role_change
  before update of role on public.users
  for each row execute function public.protect_user_role_change();

create or replace function public.create_student_for_accepted_application()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_program text;
begin
  if new.role <> 'STUDENT' then
    return new;
  end if;

  select program into v_program
  from public.student_applications
  where lower(email) = lower(new.email)
    and status = 'ACCEPTED'
  order by reviewed_at desc nulls last, submitted_at desc
  limit 1;

  -- Every student account gets a profile so the app is immediately usable.
  -- Use the accepted application's program when available, otherwise a default.
  insert into public.students (user_id, student_id_number, program)
  values (
    new.id,
    'NG-' || to_char(current_date, 'YY') || '-' ||
      upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 8)),
    coalesce(v_program, 'General Studies')
  )
  on conflict (user_id) do update
    set program = coalesce(public.students.program, excluded.program);

  return new;
end;
$$;

create trigger create_student_for_accepted_application
  after insert on public.users
  for each row execute function public.create_student_for_accepted_application();

create or replace function public.handle_application_acceptance()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_user_id uuid;
begin
  if new.status = 'ACCEPTED' and old.status is distinct from new.status then
    select id into v_user_id
    from public.users
    where lower(email) = lower(new.email) and role = 'STUDENT'
    limit 1;

    if found then
      insert into public.students (user_id, student_id_number, program)
      values (
        v_user_id,
        'NG-' || to_char(current_date, 'YY') || '-' ||
          upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 8)),
        new.program
      )
      on conflict (user_id) do update
        set program = coalesce(public.students.program, excluded.program);
    end if;
  end if;
  return new;
end;
$$;

create trigger student_application_accepted
  after update of status on public.student_applications
  for each row execute function public.handle_application_acceptance();

create or replace function public.ensure_class_capacity()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_capacity integer;
  v_enrolled integer;
begin
  if new.status <> 'ENROLLED' then
    return new;
  end if;

  if tg_op = 'UPDATE' and old.status = 'ENROLLED' and old.class_id = new.class_id then
    return new;
  end if;

  select capacity into v_capacity
  from public.classes
  where id = new.class_id
  for update;
  if not found then
    raise exception 'Course offering was not found';
  end if;

  select count(*) into v_enrolled
  from public.class_enrollments
  where class_id = new.class_id
    and status = 'ENROLLED'
    and (tg_op <> 'UPDATE' or id <> new.id);

  if v_enrolled >= v_capacity then
    raise exception 'Course enrollment capacity has been reached';
  end if;
  return new;
end;
$$;

create trigger enforce_class_enrollment_capacity
  before insert or update of class_id, status on public.class_enrollments
  for each row execute function public.ensure_class_capacity();

create or replace function public.admin_set_user_role(p_user_id uuid, p_role text)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_program text;
begin
  if public.current_app_role() is distinct from 'ADMIN' then
    raise exception 'Only administrators can change account roles';
  end if;

  if p_role not in ('STUDENT', 'LECTURER', 'STAFF', 'ADMISSION_STAFF', 'HOD', 'ADMIN') then
    raise exception 'Invalid account role';
  end if;

  if p_role = 'STUDENT' then
    select program into v_program
    from public.student_applications a
    join public.users u on lower(u.email) = lower(a.email)
    where u.id = p_user_id and a.status = 'ACCEPTED'
    order by a.reviewed_at desc nulls last, a.submitted_at desc
    limit 1;

    if not found then
      raise exception 'A student must have an accepted admission application';
    end if;
  end if;

  update public.users set role = p_role where id = p_user_id;
  if not found then
    raise exception 'User account was not found';
  end if;

  if p_role = 'LECTURER' then
    insert into public.lecturers (user_id)
    values (p_user_id)
    on conflict (user_id) do nothing;
  elsif p_role = 'STUDENT' then
    insert into public.students (user_id, student_id_number, program)
    values (
      p_user_id,
      'NG-' || to_char(current_date, 'YY') || '-' ||
        upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 8)),
      v_program
    )
    on conflict (user_id) do update
      set program = coalesce(public.students.program, excluded.program);
  end if;
end;
$$;

create or replace function public.record_fee_payment(
  p_invoice_id uuid,
  p_amount numeric,
  p_payment_method text default 'CASH',
  p_reference text default null
)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_invoice public.fee_invoices%rowtype;
  v_paid numeric(12, 2);
  v_payment_id uuid;
begin
  if coalesce(public.current_app_role(), '') not in ('ADMIN', 'STAFF', 'HOD') then
    raise exception 'Only finance staff can record fee payments';
  end if;
  if p_amount is null or p_amount <= 0 then
    raise exception 'Payment amount must be greater than zero';
  end if;

  select * into v_invoice
  from public.fee_invoices
  where id = p_invoice_id
  for update;
  if not found then
    raise exception 'Fee invoice was not found';
  end if;

  select coalesce(sum(amount), 0) into v_paid
  from public.fee_payments
  where invoice_id = p_invoice_id;
  if p_amount > v_invoice.amount - v_paid then
    raise exception 'Payment exceeds the outstanding balance';
  end if;

  insert into public.fee_payments (
    invoice_id, amount, payment_method, reference, recorded_by
  ) values (
    p_invoice_id, p_amount, coalesce(nullif(p_payment_method, ''), 'CASH'),
    nullif(p_reference, ''), auth.uid()
  )
  returning id into v_payment_id;
  return v_payment_id;
end;
$$;

create or replace view public.attendance_reports
with (security_invoker = true)
as
select
  md5(e.student_id::text || ':' || c.id::text)::uuid as id,
  e.student_id,
  c.id as class_id,
  count(sched.id)::integer as total_classes,
  count(a.id) filter (where a.status in ('PRESENT', 'LATE'))::integer as attended,
  count(a.id) filter (where a.status = 'ABSENT')::integer as absent,
  count(a.id) filter (where a.status = 'LATE')::integer as late,
  case
    when count(sched.id) = 0 then 100::numeric
    else round(
      count(a.id) filter (where a.status in ('PRESENT', 'LATE'))::numeric
      * 100 / count(sched.id),
      2
    )
  end as percentage,
  case
    when count(sched.id) = 0 then 'OK'
    when count(a.id) filter (where a.status in ('PRESENT', 'LATE'))::numeric
      * 100 / count(sched.id) >= 75 then 'OK'
    when count(a.id) filter (where a.status in ('PRESENT', 'LATE'))::numeric
      * 100 / count(sched.id) >= 60 then 'AT_RISK'
    else 'CRITICAL'
  end as status
from public.class_enrollments e
join public.classes c on c.id = e.class_id
left join public.class_schedule sched
  on sched.class_id = c.id and sched.schedule_date <= current_date
left join public.attendance a
  on a.class_schedule_id = sched.id and a.student_id = e.student_id
where e.status = 'ENROLLED'
group by e.student_id, c.id;

alter table public.users enable row level security;
alter table public.students enable row level security;
alter table public.lecturers enable row level security;
alter table public.classes enable row level security;
alter table public.class_schedule enable row level security;
alter table public.class_enrollments enable row level security;
alter table public.attendance enable row level security;
alter table public.leave_requests enable row level security;
alter table public.leave_attachments enable row level security;
alter table public.student_applications enable row level security;
alter table public.course_grades enable row level security;
alter table public.fee_invoices enable row level security;
alter table public.fee_payments enable row level security;
alter table public.notifications enable row level security;

grant usage on schema public to anonymous, authenticated;
grant select, insert on public.student_applications to anonymous;
grant select, insert, update, delete on public.users, public.students, public.lecturers,
  public.classes, public.class_schedule, public.class_enrollments, public.attendance,
  public.leave_requests, public.leave_attachments, public.student_applications,
  public.course_grades, public.fee_invoices, public.notifications to authenticated;
grant select on public.fee_payments to authenticated;
grant select on public.attendance_reports to authenticated;
grant execute on function public.current_app_role() to anonymous, authenticated;
grant execute on function public.is_lecturer_of_class(uuid) to anonymous, authenticated;
grant execute on function public.is_lecturer_for_student(uuid) to anonymous, authenticated;
grant execute on function public.can_view_user_profile(uuid) to anonymous, authenticated;
grant execute on function public.admin_set_user_role(uuid, text) to authenticated;
grant execute on function public.record_fee_payment(uuid, numeric, text, text) to authenticated;

create policy users_select_permitted on public.users
  for select to authenticated
  using (
    id = auth.uid()
    or public.current_app_role() in ('ADMIN', 'STAFF', 'HOD')
    or public.can_view_user_profile(id)
  );
create policy users_insert_self_student on public.users
  for insert to authenticated
  with check (id = auth.uid() and role = 'STUDENT');

create policy students_select_permitted on public.students
  for select to authenticated
  using (
    user_id = auth.uid()
    or public.current_app_role() in ('ADMIN', 'STAFF', 'HOD')
    or public.is_lecturer_for_student(id)
  );
create policy students_manage_staff on public.students
  for all to authenticated
  using (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'))
  with check (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'));

create policy lecturers_select_authenticated on public.lecturers
  for select to authenticated using (true);
create policy lecturers_manage_staff on public.lecturers
  for all to authenticated
  using (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'))
  with check (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'));

create policy classes_select_authenticated on public.classes
  for select to authenticated using (true);
create policy classes_manage_staff on public.classes
  for all to authenticated
  using (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'))
  with check (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'));

create policy schedules_select_permitted on public.class_schedule
  for select to authenticated
  using (
    public.current_app_role() in ('ADMIN', 'STAFF', 'HOD')
    or public.is_lecturer_of_class(class_id)
    or exists (
      select 1 from public.class_enrollments e
      join public.students s on s.id = e.student_id
      where e.class_id = class_schedule.class_id
        and e.status = 'ENROLLED'
        and s.user_id = auth.uid()
    )
  );
create policy schedules_manage_staff on public.class_schedule
  for all to authenticated
  using (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'))
  with check (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'));

create policy enrollments_select_permitted on public.class_enrollments
  for select to authenticated
  using (
    student_id in (select id from public.students where user_id = auth.uid())
    or public.current_app_role() in ('ADMIN', 'STAFF', 'HOD')
    or public.is_lecturer_of_class(class_id)
  );
create policy enrollments_manage_staff on public.class_enrollments
  for all to authenticated
  using (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'))
  with check (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'));

create policy attendance_select_permitted on public.attendance
  for select to authenticated
  using (
    student_id in (select id from public.students where user_id = auth.uid())
    or public.current_app_role() in ('ADMIN', 'STAFF', 'HOD')
    or exists (
      select 1 from public.class_schedule sched
      where sched.id = attendance.class_schedule_id
        and public.is_lecturer_of_class(sched.class_id)
    )
  );
create policy attendance_manage_assigned_lecturer on public.attendance
  for all to authenticated
  using (
    exists (
      select 1 from public.class_schedule sched
      where sched.id = attendance.class_schedule_id
        and public.is_lecturer_of_class(sched.class_id)
    )
  )
  with check (
    exists (
      select 1 from public.class_schedule sched
      where sched.id = attendance.class_schedule_id
        and public.is_lecturer_of_class(sched.class_id)
    )
    and exists (
      select 1 from public.class_enrollments e
      where e.class_id = (
        select sched.class_id from public.class_schedule sched
        where sched.id = attendance.class_schedule_id
      )
      and e.student_id = attendance.student_id
      and e.status = 'ENROLLED'
    )
  );

create policy leave_requests_select_permitted on public.leave_requests
  for select to authenticated
  using (
    student_id in (select id from public.students where user_id = auth.uid())
    or public.current_app_role() in ('ADMIN', 'STAFF', 'HOD')
    or public.is_lecturer_for_student(student_id)
  );
create policy leave_requests_insert_own on public.leave_requests
  for insert to authenticated
  with check (
    student_id in (select id from public.students where user_id = auth.uid())
    and status = 'PENDING'
    and reviewed_by is null
  );
create policy leave_requests_review_staff_or_lecturer on public.leave_requests
  for update to authenticated
  using (
    public.current_app_role() in ('ADMIN', 'STAFF', 'HOD')
    or public.is_lecturer_for_student(student_id)
  )
  with check (
    (
      public.current_app_role() in ('ADMIN', 'STAFF', 'HOD')
      or public.is_lecturer_for_student(student_id)
    )
    and reviewed_by = auth.uid()
    and status in ('APPROVED', 'REJECTED')
  );

create policy leave_attachments_select_permitted on public.leave_attachments
  for select to authenticated
  using (
    exists (
      select 1 from public.leave_requests r
      where r.id = leave_request_id
        and (
          r.student_id in (select id from public.students where user_id = auth.uid())
          or public.current_app_role() in ('ADMIN', 'STAFF', 'HOD')
          or public.is_lecturer_for_student(r.student_id)
        )
    )
  );
create policy leave_attachments_insert_own on public.leave_attachments
  for insert to authenticated
  with check (
    exists (
      select 1 from public.leave_requests r
      where r.id = leave_request_id
        and r.student_id in (select id from public.students where user_id = auth.uid())
    )
  );

create policy applications_insert_pending on public.student_applications
  for insert to anonymous, authenticated
  with check (
    status = 'PENDING'
    and reviewed_by is null
    and reviewed_at is null
  );
create policy applications_select_staff on public.student_applications
  for select to authenticated
  using (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'));
create policy applications_update_staff on public.student_applications
  for update to authenticated
  using (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'))
  with check (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'));

create policy grades_select_permitted on public.course_grades
  for select to authenticated
  using (
    student_id in (select id from public.students where user_id = auth.uid())
    or public.current_app_role() in ('ADMIN', 'STAFF', 'HOD')
    or public.is_lecturer_of_class(class_id)
  );
create policy grades_manage_assigned_lecturer on public.course_grades
  for all to authenticated
  using (public.is_lecturer_of_class(class_id))
  with check (
    public.is_lecturer_of_class(class_id)
    and entered_by = auth.uid()
    and exists (
      select 1 from public.class_enrollments e
      where e.class_id = course_grades.class_id
        and e.student_id = course_grades.student_id
        and e.status = 'ENROLLED'
    )
  );

create policy invoices_select_permitted on public.fee_invoices
  for select to authenticated
  using (
    student_id in (select id from public.students where user_id = auth.uid())
    or public.current_app_role() in ('ADMIN', 'STAFF', 'HOD')
  );
create policy invoices_manage_staff on public.fee_invoices
  for all to authenticated
  using (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'))
  with check (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'));

create policy payments_select_permitted on public.fee_payments
  for select to authenticated
  using (
    exists (
      select 1
      from public.fee_invoices i
      join public.students s on s.id = i.student_id
      where i.id = fee_payments.invoice_id and s.user_id = auth.uid()
    )
    or public.current_app_role() in ('ADMIN', 'STAFF', 'HOD')
  );

create policy notifications_select_own on public.notifications
  for select to authenticated
  using (user_id = auth.uid());
create policy notifications_update_own on public.notifications
  for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());
create policy notifications_manage_staff on public.notifications
  for all to authenticated
  using (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'))
  with check (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'));
