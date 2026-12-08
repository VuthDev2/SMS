-- KIT SMS feature extensions
alter table public.classes add column if not exists credits integer not null default 3 check (credits > 0);

create table if not exists public.course_prerequisites (
  course_code text not null,
  prerequisite_code text not null,
  created_at timestamptz not null default now(),
  primary key (course_code, prerequisite_code)
);

create table if not exists public.degree_requirements (
  id uuid primary key default gen_random_uuid(),
  program text not null,
  course_code text not null,
  course_name text,
  credits integer not null check (credits > 0),
  required boolean not null default true,
  created_at timestamptz not null default now(),
  unique (program, course_code)
);

create table if not exists public.announcements (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  body text not null,
  audience_role text check (audience_role is null or audience_role in ('STUDENT', 'LECTURER', 'STAFF', 'ADMISSION_STAFF', 'HOD', 'ADMIN')),
  class_id uuid references public.classes(id) on delete set null,
  created_by uuid not null references public.users(id) on delete cascade,
  expires_at timestamptz,
  created_at timestamptz not null default now()
);

create table if not exists public.audit_log (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.users(id) on delete set null,
  action text not null,
  table_name text not null,
  record_id text,
  old_values jsonb,
  new_values jsonb,
  created_at timestamptz not null default now()
);

create table if not exists public.grade_appeals (
  id uuid primary key default gen_random_uuid(),
  grade_id uuid not null references public.course_grades(id) on delete cascade,
  student_id uuid not null references public.students(id) on delete cascade,
  reason text not null,
  status text not null default 'PENDING'
    check (status in ('PENDING', 'APPROVED', 'REJECTED')),
  resolution text,
  reviewed_by uuid references public.users(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now()
);

create table if not exists public.registration_periods (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  start_at timestamptz not null,
  end_at timestamptz not null,
  is_active boolean not null default false,
  created_by uuid references public.users(id) on delete set null,
  created_at timestamptz not null default now(),
  check (end_at > start_at)
);

create table if not exists public.course_waitlist (
  id uuid primary key default gen_random_uuid(),
  class_id uuid not null references public.classes(id) on delete cascade,
  student_id uuid not null references public.students(id) on delete cascade,
  status text not null default 'WAITING'
    check (status in ('WAITING', 'ENROLLED', 'CANCELLED')),
  position integer not null default 0,
  created_at timestamptz not null default now(),
  unique (class_id, student_id)
);

create table if not exists public.transcripts (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students(id) on delete cascade,
  verification_code text not null unique,
  issued_by uuid references public.users(id) on delete set null,
  issued_at timestamptz not null default now(),
  notes text
);

-- RLS enable
alter table public.course_prerequisites enable row level security;
alter table public.degree_requirements enable row level security;
alter table public.announcements enable row level security;
alter table public.audit_log enable row level security;
alter table public.grade_appeals enable row level security;
alter table public.registration_periods enable row level security;
alter table public.course_waitlist enable row level security;
alter table public.transcripts enable row level security;

-- grants
grant select, insert, update, delete on public.course_prerequisites, public.degree_requirements,
  public.announcements, public.audit_log, public.grade_appeals, public.registration_periods,
  public.course_waitlist, public.transcripts to authenticated;
grant select on public.announcements to anonymous;

-- policies: course_prerequisites (staff manage, all read)
create policy prereq_select_all on public.course_prerequisites for select to authenticated using (true);
create policy prereq_manage_staff on public.course_prerequisites for all to authenticated
  using (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'))
  with check (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'));

-- degree_requirements
create policy degree_req_select_all on public.degree_requirements for select to authenticated using (true);
create policy degree_req_manage_staff on public.degree_requirements for all to authenticated
  using (public.current_app_role() = 'ADMIN')
  with check (public.current_app_role() = 'ADMIN');

-- announcements
create policy announcements_select_permitted on public.announcements for select to authenticated
  using (
    audience_role is null
    or audience_role = public.current_app_role()
    or public.current_app_role() in ('ADMIN', 'STAFF', 'HOD')
  );
create policy announcements_select_public on public.announcements for select to anonymous using (audience_role is null);
create policy announcements_manage_staff on public.announcements for all to authenticated
  using (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD', 'LECTURER'))
  with check (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD', 'LECTURER'));

-- audit_log: admin/staff read; insert via security definer only
create policy audit_log_select_staff on public.audit_log for select to authenticated
  using (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'));
create policy audit_log_insert_system on public.audit_log for insert to authenticated
  with check (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'));

-- grade_appeals
create policy grade_appeals_select_permitted on public.grade_appeals for select to authenticated
  using (
    student_id in (select id from public.students where user_id = auth.uid())
    or public.current_app_role() in ('ADMIN', 'STAFF', 'HOD')
    or exists (select 1 from public.course_grades g where g.id = grade_appeals.grade_id and public.is_lecturer_of_class(g.class_id))
  );
create policy grade_appeals_insert_own on public.grade_appeals for insert to authenticated
  with check (student_id in (select id from public.students where user_id = auth.uid()) and status = 'PENDING');
create policy grade_appeals_review_staff on public.grade_appeals for update to authenticated
  using (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD') or exists (select 1 from public.course_grades g where g.id = grade_appeals.grade_id and public.is_lecturer_of_class(g.class_id)))
  with check (status in ('APPROVED', 'REJECTED'));

-- registration_periods
create policy reg_periods_select_all on public.registration_periods for select to authenticated using (true);
create policy reg_periods_manage_staff on public.registration_periods for all to authenticated
  using (public.current_app_role() = 'ADMIN')
  with check (public.current_app_role() = 'ADMIN');

-- waitlist
create policy waitlist_select_permitted on public.course_waitlist for select to authenticated
  using (
    student_id in (select id from public.students where user_id = auth.uid())
    or public.current_app_role() in ('ADMIN', 'STAFF', 'HOD')
    or public.is_lecturer_of_class(class_id)
  );
create policy waitlist_insert_own on public.course_waitlist for insert to authenticated
  with check (student_id in (select id from public.students where user_id = auth.uid()));
create policy waitlist_manage_staff on public.course_waitlist for all to authenticated
  using (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'))
  with check (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'));

-- transcripts
create policy transcripts_select_permitted on public.transcripts for select to authenticated
  using (
    student_id in (select id from public.students where user_id = auth.uid())
    or public.current_app_role() in ('ADMIN', 'STAFF', 'HOD')
  );
create policy transcripts_manage_staff on public.transcripts for all to authenticated
  using (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'))
  with check (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'));

-- audit trigger function
create or replace function public.log_audit_change()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_user uuid := auth.uid();
begin
  if tg_op = 'INSERT' then
    insert into public.audit_log (user_id, action, table_name, record_id, new_values)
    values (v_user, 'INSERT', tg_table_name, coalesce(new.id::text, ''), to_jsonb(new));
  elsif tg_op = 'UPDATE' then
    insert into public.audit_log (user_id, action, table_name, record_id, old_values, new_values)
    values (v_user, 'UPDATE', tg_table_name, coalesce(new.id::text, ''), to_jsonb(old), to_jsonb(new));
  elsif tg_op = 'DELETE' then
    insert into public.audit_log (user_id, action, table_name, record_id, old_values)
    values (v_user, 'DELETE', tg_table_name, coalesce(old.id::text, ''), to_jsonb(old));
  end if;
  if tg_op = 'DELETE' then return old; else return new; end if;
end;
$$;

-- audit triggers on sensitive tables
drop trigger if exists audit_course_grades on public.course_grades;
create trigger audit_course_grades
  after insert or update or delete on public.course_grades
  for each row execute function public.log_audit_change();

drop trigger if exists audit_fee_invoices on public.fee_invoices;
create trigger audit_fee_invoices
  after insert or update or delete on public.fee_invoices
  for each row execute function public.log_audit_change();

drop trigger if exists audit_fee_payments on public.fee_payments;
create trigger audit_fee_payments
  after insert or update or delete on public.fee_payments
  for each row execute function public.log_audit_change();

drop trigger if exists audit_users_role on public.users;
create trigger audit_users_role
  after update of role, is_active on public.users
  for each row execute function public.log_audit_change();

grant execute on function public.log_audit_change() to authenticated;
