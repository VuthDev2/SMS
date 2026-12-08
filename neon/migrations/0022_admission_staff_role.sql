-- 0022_admission_staff_role.sql
-- Add an ADMISSION_STAFF role for staff who handle admissions.
-- Idempotent: safe to re-run.

-- 1. Relax role check constraints to include ADMISSION_STAFF.
alter table public.users
  drop constraint if exists users_role_check;
alter table public.users
  add constraint users_role_check
  check (role in ('STUDENT', 'LECTURER', 'STAFF', 'ADMISSION_STAFF', 'HOD', 'ADMIN'));

alter table public.user_roles
  drop constraint if exists user_roles_role_check;
alter table public.user_roles
  add constraint user_roles_role_check
  check (role in ('STUDENT', 'LECTURER', 'STAFF', 'ADMISSION_STAFF', 'HOD', 'ADMIN'));

alter table public.role_permissions
  drop constraint if exists role_permissions_role_check;
alter table public.role_permissions
  add constraint role_permissions_role_check
  check (role in ('STUDENT', 'LECTURER', 'STAFF', 'ADMISSION_STAFF', 'HOD', 'ADMIN'));

-- announcements audience_role (if present)
do $$
begin
  if exists (select 1 from information_schema.columns where table_schema='public' and table_name='announcements' and column_name='audience_role') then
    alter table public.announcements drop constraint if exists announcements_audience_role_check;
    alter table public.announcements add constraint announcements_audience_role_check
      check (audience_role is null or audience_role in ('STUDENT', 'LECTURER', 'STAFF', 'ADMISSION_STAFF', 'HOD', 'ADMIN'));
  end if;
end $$;

-- 2. Role rank.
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

-- 3. Permission seed.
insert into public.role_permissions (role, permission) values
  ('ADMISSION_STAFF', 'dashboard:view'),
  ('ADMISSION_STAFF', 'profile:view'),
  ('ADMISSION_STAFF', 'notifications:view'),
  ('ADMISSION_STAFF', 'requests:view'),
  ('ADMISSION_STAFF', 'announcements:view'),
  ('ADMISSION_STAFF', 'admissions:view'),
  ('ADMISSION_STAFF', 'students:view'),
  ('ADMISSION_STAFF', 'transcripts:view'),
  ('ADMISSION_STAFF', 'courses:view')
on conflict do nothing;

-- 4. grant_user_role validation.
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

-- 5. RLS: allow ADMISSION_STAFF on student_applications.
drop policy if exists applications_select_staff on public.student_applications;
create policy applications_select_staff on public.student_applications
  for select to authenticated
  using (public.current_app_role() in ('ADMIN', 'STAFF', 'ADMISSION_STAFF', 'HOD'));

drop policy if exists applications_update_staff on public.student_applications;
create policy applications_update_staff on public.student_applications
  for update to authenticated
  using (public.current_app_role() in ('ADMIN', 'STAFF', 'ADMISSION_STAFF', 'HOD'))
  with check (public.current_app_role() in ('ADMIN', 'STAFF', 'ADMISSION_STAFF', 'HOD'));
