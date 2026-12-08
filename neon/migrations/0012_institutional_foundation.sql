-- Phase 1: institutional foundation.
--
-- Adds the reference models the rest of the roadmap depends on (institution,
-- faculty, department, program, academic term, course catalog), replaces the
-- single `users.role` flag as the authorization source of truth with scoped
-- `user_roles` + a data-driven permission matrix, and hardens `audit_log` into
-- an append-only trail with lifecycle triggers.
--
-- The migration is additive and idempotent. Existing text columns
-- (`users.department`, `students.program`, `classes.course_code`,
-- `classes.semester`) stay in place and are backfilled into the new models, so
-- the current application keeps working while screens migrate over.

begin;

-- ---------------------------------------------------------------------------
-- 1. Institution hierarchy
-- ---------------------------------------------------------------------------

create table if not exists public.institutions (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  name text not null,
  short_name text,
  timezone text not null default 'Asia/Phnom_Penh',
  default_locale text not null default 'en',
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.faculties (
  id uuid primary key default gen_random_uuid(),
  institution_id uuid not null references public.institutions(id) on delete restrict,
  code text not null,
  name text not null,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  unique (institution_id, code)
);

create table if not exists public.departments (
  id uuid primary key default gen_random_uuid(),
  faculty_id uuid not null references public.faculties(id) on delete restrict,
  code text not null,
  name text not null,
  description text,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  unique (faculty_id, code)
);

create unique index if not exists departments_faculty_name_idx
  on public.departments (faculty_id, lower(name));

create table if not exists public.programs (
  id uuid primary key default gen_random_uuid(),
  department_id uuid not null references public.departments(id) on delete restrict,
  code text not null,
  name text not null,
  degree_level text not null default 'BACHELOR'
    check (degree_level in ('CERTIFICATE', 'DIPLOMA', 'ASSOCIATE', 'BACHELOR', 'MASTER', 'DOCTORATE')),
  credits_required integer check (credits_required is null or credits_required > 0),
  duration_terms integer check (duration_terms is null or duration_terms > 0),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  unique (department_id, code)
);

create unique index if not exists programs_name_idx on public.programs (lower(name));

create table if not exists public.academic_terms (
  id uuid primary key default gen_random_uuid(),
  institution_id uuid not null references public.institutions(id) on delete restrict,
  code text not null,
  name text not null,
  term_type text not null default 'SEMESTER'
    check (term_type in ('SEMESTER', 'TRIMESTER', 'QUARTER', 'SUMMER', 'INTERSESSION')),
  starts_on date not null,
  ends_on date not null,
  registration_opens_at timestamptz,
  registration_closes_at timestamptz,
  is_current boolean not null default false,
  created_at timestamptz not null default now(),
  check (ends_on > starts_on),
  check (registration_closes_at is null or registration_opens_at is null
    or registration_closes_at > registration_opens_at),
  unique (institution_id, code)
);

-- Exactly one open term per institution, and no duplicate term names.
create unique index if not exists academic_terms_one_current_idx
  on public.academic_terms (institution_id) where is_current;
create unique index if not exists academic_terms_name_idx
  on public.academic_terms (institution_id, lower(name));

create table if not exists public.courses (
  id uuid primary key default gen_random_uuid(),
  institution_id uuid not null references public.institutions(id) on delete restrict,
  department_id uuid references public.departments(id) on delete set null,
  code text not null,
  title text not null,
  credits integer not null default 3 check (credits between 1 and 12),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  unique (institution_id, code)
);

create index if not exists courses_department_idx on public.courses (department_id);

-- ---------------------------------------------------------------------------
-- 2. Link existing operational tables to the new models
-- ---------------------------------------------------------------------------

alter table public.users
  add column if not exists department_id uuid references public.departments(id) on delete set null;

alter table public.students
  add column if not exists program_id uuid references public.programs(id) on delete set null;

alter table public.classes
  add column if not exists course_id uuid references public.courses(id) on delete set null,
  add column if not exists term_id uuid references public.academic_terms(id) on delete set null;

create index if not exists users_department_idx on public.users (department_id);
create index if not exists students_program_id_idx on public.students (program_id);
create index if not exists classes_course_idx on public.classes (course_id);
create index if not exists classes_term_idx on public.classes (term_id);

-- Student lifecycle is explicit. `INACTIVE` was the old catch-all and now maps
-- to WITHDRAWN; every other state names a concrete step in the lifecycle.
update public.students set status = 'WITHDRAWN' where status = 'INACTIVE';
update public.students
set status = 'ACTIVE'
where status not in ('APPLICANT', 'ADMITTED', 'ACTIVE', 'ON_LEAVE', 'SUSPENDED', 'WITHDRAWN', 'GRADUATED');

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'students_status_check' and conrelid = 'public.students'::regclass
  ) then
    alter table public.students
      add constraint students_status_check
      check (status in ('APPLICANT', 'ADMITTED', 'ACTIVE', 'ON_LEAVE', 'SUSPENDED', 'WITHDRAWN', 'GRADUATED'));
  end if;
end $$;

-- ---------------------------------------------------------------------------
-- 3. Seed the institution structure for the existing data
-- ---------------------------------------------------------------------------

insert into public.institutions (code, name, short_name)
select 'KIT', 'KïTH Institute of Technology', 'KIT'
where not exists (select 1 from public.institutions where code = 'KIT');

insert into public.faculties (institution_id, code, name)
select i.id, f.code, f.name
from public.institutions i
cross join (values
  ('ENG', 'Faculty of Engineering'),
  ('MGT', 'Faculty of Management')
) as f(code, name)
where i.code = 'KIT'
on conflict (institution_id, code) do nothing;

insert into public.departments (faculty_id, code, name, description)
select f.id, d.code, d.name, d.description
from public.faculties f
join (values
  ('ENG', 'SWE',  'Software Engineering', null::text),
  ('ENG', 'AIML', 'AI & Machine Learning', null::text),
  ('ENG', 'CYBR', 'Cyber Security', null::text),
  ('MGT', 'TOUR', 'Tourism Management', null::text),
  ('MGT', 'BBA',  'Business Administration', null::text),
  ('MGT', 'MGMT', 'Management', null::text)
) as d(faculty_code, code, name, description) on d.faculty_code = f.code
where not exists (
  select 1 from public.departments x
  where x.faculty_id = f.id and lower(x.name) = lower(d.name)
);

-- Any department or program name already present in the data but not covered
-- above gets a home under the first faculty, so no record is left unlinked.
do $$
declare
  v_name text;
  v_faculty uuid;
  v_code text;
begin
  for v_name in
    select distinct btrim(department) from public.users
      where nullif(btrim(department), '') is not null
    union
    select distinct btrim(program) from public.students
      where nullif(btrim(program), '') is not null
  loop
    if exists (select 1 from public.departments d where lower(d.name) = lower(v_name)) then
      continue;
    end if;

    select id into v_faculty from public.faculties order by code limit 1;
    v_code := upper(regexp_replace(v_name, '[^a-zA-Z0-9]+', '', 'g'));
    v_code := substr(coalesce(nullif(v_code, ''), 'GEN'), 1, 8) || '-' || substr(md5(v_name), 1, 4);
    insert into public.departments (faculty_id, code, name)
    values (v_faculty, v_code, v_name);
  end loop;
end $$;

insert into public.programs (department_id, code, name)
select d.id, p.code, p.name
from public.departments d
join (values
  ('Software Engineering', 'SWE',  'Software Engineering'),
  ('AI & Machine Learning', 'AIML', 'AI & Machine Learning'),
  ('Cyber Security', 'CYBR', 'Cyber Security'),
  ('Tourism Management', 'TOUR', 'Tourism Management'),
  ('Business Administration', 'BBA', 'Business Administration')
) as p(department_name, code, name) on lower(d.name) = lower(p.department_name)
where not exists (
  select 1 from public.programs x where lower(x.name) = lower(p.name)
);

do $$
declare
  v_name text;
  v_department uuid;
  v_code text;
begin
  for v_name in
    select distinct btrim(program) from public.students
      where nullif(btrim(program), '') is not null
    union
    select distinct btrim(program) from public.degree_requirements
    union
    select distinct btrim(program) from public.student_applications
      where nullif(btrim(program), '') is not null
  loop
    if exists (select 1 from public.programs p where lower(p.name) = lower(v_name)) then
      continue;
    end if;

    select id into v_department from public.departments d where lower(d.name) = lower(v_name);
    if v_department is null then
      select id into v_department from public.departments order by name limit 1;
    end if;

    v_code := upper(regexp_replace(v_name, '[^a-zA-Z0-9]+', '', 'g'));
    v_code := substr(coalesce(nullif(v_code, ''), 'GEN'), 1, 8) || '-' || substr(md5(v_name), 1, 4);
    insert into public.programs (department_id, code, name)
    values (v_department, v_code, v_name);
  end loop;
end $$;

insert into public.academic_terms (
  institution_id, code, name, term_type, starts_on, ends_on, is_current
)
select i.id, '2026-FALL', 'Fall 2026', 'SEMESTER',
       date '2026-09-01', date '2027-01-15',
       not exists (select 1 from public.academic_terms where is_current)
from public.institutions i
where i.code = 'KIT'
  and not exists (
    select 1 from public.academic_terms t
    where t.institution_id = i.id and lower(t.name) = lower('Fall 2026')
  );

-- Course catalog: required courses from the degree requirements plus any course
-- that only exists as a class offering.
insert into public.courses (institution_id, code, title, credits)
select i.id, dr.course_code, coalesce(min(dr.course_name), dr.course_code), max(dr.credits)
from public.degree_requirements dr
cross join public.institutions i
where i.code = 'KIT'
group by i.id, dr.course_code
on conflict (institution_id, code) do nothing;

insert into public.courses (institution_id, code, title, credits)
select i.id, c.course_code, min(c.course_name), max(c.credits)
from public.classes c
cross join public.institutions i
where i.code = 'KIT'
group by i.id, c.course_code
on conflict (institution_id, code) do nothing;

-- A course belongs to a department only when exactly one program owns it;
-- shared service courses stay institution-wide.
update public.courses course
set department_id = owned.department_id
from (
  select dr.course_code, (array_agg(distinct p.department_id))[1] as department_id
  from public.degree_requirements dr
  join public.programs p on lower(p.name) = lower(dr.program)
  group by dr.course_code
  having count(distinct p.department_id) = 1
) owned
where course.code = owned.course_code
  and course.department_id is null;

-- ---------------------------------------------------------------------------
-- 4. Backfill the operational tables
-- ---------------------------------------------------------------------------

update public.users u
set department_id = d.id
from public.departments d
where u.department_id is null
  and nullif(btrim(u.department), '') is not null
  and lower(btrim(u.department)) = lower(d.name);

update public.students s
set program_id = p.id
from public.programs p
where s.program_id is null
  and nullif(btrim(s.program), '') is not null
  and lower(btrim(s.program)) = lower(p.name);

update public.classes c
set course_id = course.id
from public.courses course
where c.course_id is null
  and course.code = c.course_code;

update public.classes c
set term_id = t.id
from public.academic_terms t
where c.term_id is null
  and lower(t.name) = lower(c.semester);

-- ---------------------------------------------------------------------------
-- 5. Role assignments and the permission matrix
-- ---------------------------------------------------------------------------

create table if not exists public.role_permissions (
  role text not null
    check (role in ('STUDENT', 'LECTURER', 'STAFF', 'ADMISSION_STAFF', 'HOD', 'ADMIN')),
  permission text not null,
  primary key (role, permission)
);

create table if not exists public.user_roles (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.users(id) on delete cascade,
  role text not null
    check (role in ('STUDENT', 'LECTURER', 'STAFF', 'ADMISSION_STAFF', 'HOD', 'ADMIN')),
  scope_type text not null default 'INSTITUTION'
    check (scope_type in ('INSTITUTION', 'FACULTY', 'DEPARTMENT', 'PROGRAM', 'COURSE_OFFERING')),
  scope_id uuid,
  granted_by uuid references public.users(id) on delete set null,
  granted_at timestamptz not null default now(),
  revoked_by uuid references public.users(id) on delete set null,
  revoked_at timestamptz,
  constraint user_roles_scope_check check (
    (scope_type = 'INSTITUTION' and scope_id is null)
    or (scope_type <> 'INSTITUTION' and scope_id is not null)
  ),
  constraint user_roles_revocation_check check (
    (revoked_at is null and revoked_by is null)
    or revoked_at is not null
  )
);

-- One active grant per role and scope; revoked grants stay for history.
create unique index if not exists user_roles_active_grant_idx
  on public.user_roles (
    user_id, role, scope_type,
    coalesce(scope_id, '00000000-0000-0000-0000-000000000000'::uuid)
  )
  where revoked_at is null;

create index if not exists user_roles_user_idx on public.user_roles (user_id, role);

create or replace function public.app_role_rank(p_role text)
returns integer
language sql
immutable
as $$
  select case p_role
    when 'STUDENT' then 10
    when 'LECTURER' then 20
    when 'STAFF' then 30
    when 'ADMISSION_STAFF' then 31
    when 'HOD' then 40
    when 'ADMIN' then 50
    else 0
  end
$$;

insert into public.role_permissions (role, permission)
select role, permission
from (values
  ('STUDENT', 'dashboard:view'),
  ('STUDENT', 'profile:view'),
  ('STUDENT', 'notifications:view'),
  ('STUDENT', 'requests:view'),
  ('STUDENT', 'announcements:view'),
  ('STUDENT', 'grade-appeals:view'),
  ('STUDENT', 'courses:view'),
  ('STUDENT', 'timetable:view'),
  ('STUDENT', 'attendance:view'),
  ('STUDENT', 'grades:view'),
  ('STUDENT', 'degree-progress:view'),
  ('STUDENT', 'registration:view'),
  ('STUDENT', 'fees:view'),
  ('STUDENT', 'leaves:view'),

  ('LECTURER', 'dashboard:view'),
  ('LECTURER', 'profile:view'),
  ('LECTURER', 'notifications:view'),
  ('LECTURER', 'requests:view'),
  ('LECTURER', 'announcements:view'),
  ('LECTURER', 'grade-appeals:view'),
  ('LECTURER', 'courses:view'),
  ('LECTURER', 'timetable:view'),
  ('LECTURER', 'grades:view'),
  ('LECTURER', 'mark-attendance:view'),
  ('LECTURER', 'leave-reviews:view'),

  ('STAFF', 'dashboard:view'),
  ('STAFF', 'profile:view'),
  ('STAFF', 'notifications:view'),
  ('STAFF', 'requests:view'),
  ('STAFF', 'announcements:view'),
  ('STAFF', 'grade-appeals:view'),
  ('STAFF', 'courses:view'),
  ('STAFF', 'timetable:view'),
  ('STAFF', 'fees:view'),
  ('STAFF', 'leaves:view'),
  ('STAFF', 'admissions:view'),
  ('STAFF', 'students:view'),
  ('STAFF', 'transcripts:view'),
  ('STAFF', 'documents:view'),
  ('STAFF', 'workflow:view'),
  ('ADMISSION_STAFF', 'dashboard:view'),
  ('ADMISSION_STAFF', 'profile:view'),
  ('ADMISSION_STAFF', 'notifications:view'),
  ('ADMISSION_STAFF', 'requests:view'),
  ('ADMISSION_STAFF', 'announcements:view'),
  ('ADMISSION_STAFF', 'admissions:view'),
  ('ADMISSION_STAFF', 'students:view'),
  ('ADMISSION_STAFF', 'transcripts:view'),
  ('ADMISSION_STAFF', 'courses:view'),

  ('HOD', 'dashboard:view'),
  ('HOD', 'profile:view'),
  ('HOD', 'notifications:view'),
  ('HOD', 'requests:view'),
  ('HOD', 'announcements:view'),
  ('HOD', 'grade-appeals:view'),
  ('HOD', 'courses:view'),
  ('HOD', 'timetable:view'),
  ('HOD', 'fees:view'),
  ('HOD', 'analytics:view'),
  ('HOD', 'at-risk:view'),
  ('HOD', 'reports:view'),
  ('HOD', 'admissions:view'),
  ('HOD', 'students:view'),

  ('ADMIN', 'dashboard:view'),
  ('ADMIN', 'profile:view'),
  ('ADMIN', 'notifications:view'),
  ('ADMIN', 'requests:view'),
  ('ADMIN', 'announcements:view'),
  ('ADMIN', 'grade-appeals:view'),
  ('ADMIN', 'courses:view'),
  ('ADMIN', 'timetable:view'),
  ('ADMIN', 'fees:view'),
  ('ADMIN', 'leaves:view'),
  ('ADMIN', 'admissions:view'),
  ('ADMIN', 'students:view'),
  ('ADMIN', 'transcripts:view'),
  ('ADMIN', 'documents:view'),
  ('ADMIN', 'workflow:view'),
  ('ADMIN', 'analytics:view'),
  ('ADMIN', 'at-risk:view'),
  ('ADMIN', 'reports:view'),
  ('ADMIN', 'users:manage'),
  ('ADMIN', 'settings:manage'),
  ('ADMIN', 'audit-log:view'),
  ('ADMIN', 'academic-setup:view')
) as seed(role, permission)
on conflict (role, permission) do nothing;

-- Backfill one institution-wide active role per existing account. `users.role`
-- stays the primary role that existing RLS policies read.
insert into public.user_roles (user_id, role, scope_type)
select u.id, u.role, 'INSTITUTION'
from public.users u
where not exists (
  select 1 from public.user_roles r
  where r.user_id = u.id and r.role = u.role
    and r.scope_type = 'INSTITUTION' and r.revoked_at is null
);

create or replace function public.has_role(p_role text)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1
    from public.user_roles r
    join public.users u on u.id = r.user_id
    where r.user_id = auth.uid()
      and r.role = p_role
      and r.revoked_at is null
      and u.is_active
  )
$$;

create or replace function public.has_permission(p_permission text)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1
    from public.user_roles r
    join public.role_permissions rp on rp.role = r.role
    join public.users u on u.id = r.user_id
    where r.user_id = auth.uid()
      and r.revoked_at is null
      and rp.permission = p_permission
      and u.is_active
  )
$$;

-- Keep `users.role` and `user_roles` consistent in both directions.
create or replace function public.sync_user_roles_from_primary()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if coalesce(current_setting('app.role_sync', true), '') = 'on' then
    return new;
  end if;

  update public.user_roles
  set revoked_at = now()
  where user_id = new.id
    and revoked_at is null
    and role is distinct from new.role;

  insert into public.user_roles (user_id, role, scope_type)
  select new.id, new.role, 'INSTITUTION'
  where not exists (
    select 1 from public.user_roles
    where user_id = new.id and role = new.role
      and scope_type = 'INSTITUTION' and revoked_at is null
  );

  return new;
end;
$$;

drop trigger if exists sync_user_roles_after_role_change on public.users;
create trigger sync_user_roles_after_role_change
  after update of role on public.users
  for each row execute function public.sync_user_roles_from_primary();

create or replace function public.assign_primary_role_on_insert()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  insert into public.user_roles (user_id, role, scope_type)
  values (new.id, new.role, 'INSTITUTION');
  return new;
end;
$$;

drop trigger if exists assign_primary_role_on_insert on public.users;
create trigger assign_primary_role_on_insert
  after insert on public.users
  for each row execute function public.assign_primary_role_on_insert();

-- Allow the internal role-sync path to rewrite `users.role` without tripping
-- the admin-only protection trigger.
create or replace function public.protect_user_role_change()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if new.role is distinct from old.role
    and coalesce(current_setting('app.role_sync', true), '') <> 'on'
    and auth.uid() is not null
    and public.current_app_role() is distinct from 'ADMIN' then
    raise exception 'Only administrators can change account roles';
  end if;
  return new;
end;
$$;

create or replace function public.sync_primary_role_from_user_roles(p_user_id uuid)
returns text
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_role text;
begin
  select r.role into v_role
  from public.user_roles r
  where r.user_id = p_user_id and r.revoked_at is null
  order by public.app_role_rank(r.role) desc, r.granted_at desc
  limit 1;

  if v_role is null then
    raise exception 'A user must keep at least one active role';
  end if;

  perform set_config('app.role_sync', 'on', true);
  update public.users set role = v_role where id = p_user_id;
  return v_role;
end;
$$;

create or replace function public.grant_user_role(
  p_user_id uuid,
  p_role text,
  p_scope_type text default 'INSTITUTION',
  p_scope_id uuid default null
)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_id uuid;
  v_scope_id uuid := p_scope_id;
begin
  if public.current_app_role() is distinct from 'ADMIN' then
    raise exception 'Only administrators can grant roles';
  end if;
  if p_role not in ('STUDENT', 'LECTURER', 'STAFF', 'ADMISSION_STAFF', 'HOD', 'ADMIN') then
    raise exception 'Invalid role';
  end if;
  if p_scope_type not in ('INSTITUTION', 'FACULTY', 'DEPARTMENT', 'PROGRAM', 'COURSE_OFFERING') then
    raise exception 'Invalid role scope';
  end if;
  if p_scope_type = 'INSTITUTION' then
    v_scope_id := null;
  elsif v_scope_id is null then
    raise exception 'A scoped role needs a scope identifier';
  end if;
  if not exists (select 1 from public.users where id = p_user_id) then
    raise exception 'User account was not found';
  end if;

  select id into v_id
  from public.user_roles
  where user_id = p_user_id
    and role = p_role
    and scope_type = p_scope_type
    and coalesce(scope_id, '00000000-0000-0000-0000-000000000000'::uuid)
      = coalesce(v_scope_id, '00000000-0000-0000-0000-000000000000'::uuid)
    and revoked_at is null;

  if v_id is null then
    insert into public.user_roles (user_id, role, scope_type, scope_id, granted_by)
    values (p_user_id, p_role, p_scope_type, v_scope_id, auth.uid())
    returning id into v_id;
  end if;

  perform public.sync_primary_role_from_user_roles(p_user_id);
  return v_id;
end;
$$;

create or replace function public.revoke_user_role(p_user_role_id uuid)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_grant public.user_roles%rowtype;
begin
  if public.current_app_role() is distinct from 'ADMIN' then
    raise exception 'Only administrators can revoke roles';
  end if;

  select * into v_grant
  from public.user_roles
  where id = p_user_role_id
  for update;
  if not found then
    raise exception 'Role grant was not found';
  end if;
  if v_grant.revoked_at is not null then
    return v_grant.id;
  end if;

  if not exists (
    select 1 from public.user_roles
    where user_id = v_grant.user_id and revoked_at is null and id <> v_grant.id
  ) then
    raise exception 'Cannot remove the last active role; assign another role first';
  end if;

  update public.user_roles
  set revoked_at = now(), revoked_by = auth.uid()
  where id = v_grant.id;

  perform public.sync_primary_role_from_user_roles(v_grant.user_id);
  return v_grant.id;
end;
$$;

-- ---------------------------------------------------------------------------
-- 6. Audit trail: append-only, actor-attributed, lifecycle-aware
-- ---------------------------------------------------------------------------

alter table public.audit_log
  add column if not exists actor_role text,
  add column if not exists entity_type text,
  add column if not exists source text not null default 'APP',
  add column if not exists occurred_at timestamptz;

-- The trail is append-only, so the upgrade backfill runs with the guard off.
drop trigger if exists audit_log_immutable on public.audit_log;

update public.audit_log
set occurred_at = created_at
where occurred_at is null;

update public.audit_log
set entity_type = table_name
where entity_type is null;

alter table public.audit_log
  alter column occurred_at set default now(),
  alter column occurred_at set not null,
  alter column entity_type set default 'unknown';

create index if not exists audit_log_entity_occurred_idx
  on public.audit_log (table_name, occurred_at desc);
create index if not exists audit_log_actor_occurred_idx
  on public.audit_log (user_id, occurred_at desc);

create or replace function public.log_audit_change()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_user uuid := auth.uid();
  v_role text;
  v_record text;
  v_before jsonb;
  v_after jsonb;
begin
  if v_user is not null then
    select role into v_role from public.users where id = v_user;
  end if;

  if tg_op = 'INSERT' then
    v_after := to_jsonb(new);
  elsif tg_op = 'UPDATE' then
    v_before := to_jsonb(old);
    v_after := to_jsonb(new);
  else
    v_before := to_jsonb(old);
  end if;

  v_record := coalesce(v_after ->> 'id', v_before ->> 'id');

  insert into public.audit_log (
    user_id, actor_role, action, table_name, entity_type, record_id, old_values, new_values
  ) values (
    v_user, v_role, tg_op, tg_table_name, tg_table_name, v_record, v_before, v_after
  );

  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end;
$$;

create or replace function public.prevent_audit_log_mutation()
returns trigger
language plpgsql
as $$
begin
  raise exception 'Audit log entries are append-only and cannot be changed or removed';
end;
$$;

create trigger audit_log_immutable
  before update or delete on public.audit_log
  for each row execute function public.prevent_audit_log_mutation();

-- Existing triggers cover grades, invoices, payments, and user role changes.
-- Extend coverage to the rest of the student lifecycle.
drop trigger if exists audit_attendance on public.attendance;
create trigger audit_attendance
  after insert or update or delete on public.attendance
  for each row execute function public.log_audit_change();

drop trigger if exists audit_leave_requests on public.leave_requests;
create trigger audit_leave_requests
  after insert or update or delete on public.leave_requests
  for each row execute function public.log_audit_change();

drop trigger if exists audit_student_applications on public.student_applications;
create trigger audit_student_applications
  after insert or update or delete on public.student_applications
  for each row execute function public.log_audit_change();

drop trigger if exists audit_students on public.students;
create trigger audit_students
  after insert or update or delete on public.students
  for each row execute function public.log_audit_change();

drop trigger if exists audit_class_enrollments on public.class_enrollments;
create trigger audit_class_enrollments
  after insert or update or delete on public.class_enrollments
  for each row execute function public.log_audit_change();

drop trigger if exists audit_transcripts on public.transcripts;
create trigger audit_transcripts
  after insert or update or delete on public.transcripts
  for each row execute function public.log_audit_change();

drop trigger if exists audit_user_roles on public.user_roles;
create trigger audit_user_roles
  after insert or update or delete on public.user_roles
  for each row execute function public.log_audit_change();

drop trigger if exists audit_courses on public.courses;
create trigger audit_courses
  after insert or update or delete on public.courses
  for each row execute function public.log_audit_change();

drop trigger if exists audit_academic_terms on public.academic_terms;
create trigger audit_academic_terms
  after insert or update or delete on public.academic_terms
  for each row execute function public.log_audit_change();

-- ---------------------------------------------------------------------------
-- 7. RLS, grants, and policies for the new tables
-- ---------------------------------------------------------------------------

alter table public.institutions enable row level security;
alter table public.faculties enable row level security;
alter table public.departments enable row level security;
alter table public.programs enable row level security;
alter table public.academic_terms enable row level security;
alter table public.courses enable row level security;
alter table public.user_roles enable row level security;
alter table public.role_permissions enable row level security;

grant select on public.institutions, public.faculties, public.departments,
  public.programs, public.academic_terms, public.courses, public.role_permissions
  to authenticated;
grant select, insert, update, delete on public.institutions, public.faculties,
  public.departments, public.programs, public.academic_terms, public.courses,
  public.user_roles, public.role_permissions
  to authenticated;

grant execute on function public.app_role_rank(text) to authenticated;
grant execute on function public.has_role(text) to authenticated;
grant execute on function public.has_permission(text) to authenticated;
grant execute on function public.grant_user_role(uuid, text, text, uuid) to authenticated;
grant execute on function public.revoke_user_role(uuid) to authenticated;
revoke all on function public.sync_primary_role_from_user_roles(uuid) from public;
grant execute on function public.sync_primary_role_from_user_roles(uuid) to authenticated;

-- The audit trail is written only by security-definer triggers. Clients may
-- read it; nobody can insert forged rows or rewrite history.
revoke insert, update, delete on public.audit_log from authenticated, anonymous;
revoke update, delete on public.audit_log from public;
grant select on public.audit_log to authenticated;

drop policy if exists audit_log_insert_system on public.audit_log;

-- Reference data: readable by every signed-in user, managed by registrar staff.
drop policy if exists institutions_select_authenticated on public.institutions;
drop policy if exists institutions_manage_staff on public.institutions;
drop policy if exists faculties_select_authenticated on public.faculties;
drop policy if exists faculties_manage_staff on public.faculties;
drop policy if exists departments_select_authenticated on public.departments;
drop policy if exists departments_manage_staff on public.departments;
drop policy if exists programs_select_authenticated on public.programs;
drop policy if exists programs_manage_staff on public.programs;
drop policy if exists academic_terms_select_authenticated on public.academic_terms;
drop policy if exists academic_terms_manage_staff on public.academic_terms;
drop policy if exists courses_select_authenticated on public.courses;
drop policy if exists courses_manage_staff on public.courses;
drop policy if exists role_permissions_select_authenticated on public.role_permissions;
drop policy if exists role_permissions_manage_admin on public.role_permissions;
drop policy if exists user_roles_select_own_or_staff on public.user_roles;
drop policy if exists user_roles_manage_admin on public.user_roles;

create policy institutions_select_authenticated on public.institutions
  for select to authenticated using (true);
create policy institutions_manage_staff on public.institutions
  for all to authenticated
  using (public.current_app_role() = 'ADMIN')
  with check (public.current_app_role() = 'ADMIN');

create policy faculties_select_authenticated on public.faculties
  for select to authenticated using (true);
create policy faculties_manage_staff on public.faculties
  for all to authenticated
  using (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'))
  with check (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'));

create policy departments_select_authenticated on public.departments
  for select to authenticated using (true);
create policy departments_manage_staff on public.departments
  for all to authenticated
  using (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'))
  with check (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'));

create policy programs_select_authenticated on public.programs
  for select to authenticated using (true);
create policy programs_manage_staff on public.programs
  for all to authenticated
  using (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'))
  with check (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'));

create policy academic_terms_select_authenticated on public.academic_terms
  for select to authenticated using (true);
create policy academic_terms_manage_staff on public.academic_terms
  for all to authenticated
  using (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'))
  with check (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'));

create policy courses_select_authenticated on public.courses
  for select to authenticated using (true);
create policy courses_manage_staff on public.courses
  for all to authenticated
  using (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'))
  with check (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'));

create policy role_permissions_select_authenticated on public.role_permissions
  for select to authenticated using (true);
create policy role_permissions_manage_admin on public.role_permissions
  for all to authenticated
  using (public.current_app_role() = 'ADMIN')
  with check (public.current_app_role() = 'ADMIN');

-- A user can always see their own grants. Role changes go through the
-- admin-only RPCs above; direct writes are limited to administrators.
create policy user_roles_select_own_or_staff on public.user_roles
  for select to authenticated
  using (
    user_id = auth.uid()
    or public.current_app_role() in ('ADMIN', 'STAFF', 'HOD')
  );
create policy user_roles_manage_admin on public.user_roles
  for all to authenticated
  using (public.current_app_role() = 'ADMIN')
  with check (public.current_app_role() = 'ADMIN');

commit;
