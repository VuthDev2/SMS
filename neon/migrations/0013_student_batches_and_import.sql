-- Student batches (1-15) and bulk roster import.
--
-- Batch is a nullable integer so existing records keep working until staff set
-- a batch. The import RPC creates roster records for students who do not have
-- a Neon Auth account yet; those accounts can still sign up later with the
-- same email and be linked by staff.

begin;

-- ---------------------------------------------------------------------------
-- 1. Batch column
-- ---------------------------------------------------------------------------

alter table public.students
  add column if not exists batch integer;

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'students_batch_check' and conrelid = 'public.students'::regclass
  ) then
    alter table public.students
      add constraint students_batch_check
      check (batch is null or batch between 1 and 15);
  end if;
end $$;

create index if not exists students_batch_idx on public.students (batch);

-- ---------------------------------------------------------------------------
-- 2. Allow the roster import to create profile-only users
--
-- Normal sign-ups must still have a matching Neon Auth account. The import
-- function sets an internal transaction-local flag before inserting a user, so
-- only that security-definer path may create a profile ahead of the account.
-- ---------------------------------------------------------------------------

create or replace function public.sync_user_profile_identity()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_email text;
  v_name text;
begin
  if coalesce(current_setting('app.student_import', true), '') = 'on' then
    return new;
  end if;

  if auth.uid() is not null and auth.uid() is distinct from new.id then
    raise exception 'A user profile can only be created for the signed-in account';
  end if;

  select email, name into v_email, v_name
  from neon_auth."user"
  where id = new.id;

  if not found then
    raise exception 'The Neon Auth account was not found';
  end if;

  new.email := v_email;
  new.full_name := coalesce(nullif(v_name, ''), new.full_name, '');
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- 3. Bulk import
--
-- p_students is a JSON array of:
--   full_name, email, phone, student_id_number, faculty, major,
--   batch, year_level, status
--
-- Rows that already match a user by email are updated; new emails get a
-- profile-only user and a student record. Per-row failures are returned in
-- `errors` and do not roll back successful rows.
-- ---------------------------------------------------------------------------

create or replace function public.import_students(p_students jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_row jsonb;
  v_index integer := 0;
  v_created integer := 0;
  v_updated integer := 0;
  v_errors jsonb := '[]'::jsonb;

  v_email text;
  v_full_name text;
  v_phone text;
  v_student_number text;
  v_faculty text;
  v_major text;
  v_batch integer;
  v_year integer;
  v_status text;
  v_user_id uuid;
  v_existing_student uuid;
begin
  if public.current_app_role() not in ('ADMIN', 'STAFF', 'HOD') then
    raise exception 'Only staff and administrators can import students';
  end if;
  if jsonb_typeof(p_students) is distinct from 'array' then
    raise exception 'Import payload must be a JSON array';
  end if;
  if jsonb_array_length(p_students) > 1000 then
    raise exception 'Import at most 1000 students at a time';
  end if;

  perform set_config('app.student_import', 'on', true);

  for v_row in select * from jsonb_array_elements(p_students)
  loop
    v_index := v_index + 1;
    begin
      v_email := lower(btrim(coalesce(v_row ->> 'email', '')));
      v_full_name := btrim(coalesce(v_row ->> 'full_name', ''));
      v_phone := nullif(btrim(coalesce(v_row ->> 'phone', '')), '');
      v_student_number := nullif(btrim(coalesce(v_row ->> 'student_id_number', '')), '');
      v_faculty := nullif(btrim(coalesce(v_row ->> 'faculty', '')), '');
      v_major := nullif(btrim(coalesce(v_row ->> 'major', '')), '');
      v_status := upper(btrim(coalesce(v_row ->> 'status', 'ACTIVE')));

      if v_full_name = '' then
        raise exception 'Full name is required';
      end if;
      if v_email = '' or v_email !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then
        raise exception 'A valid email is required';
      end if;

      v_batch := nullif(btrim(coalesce(v_row ->> 'batch', '')), '')::integer;
      if v_batch is null or v_batch < 1 or v_batch > 15 then
        raise exception 'Batch must be between 1 and 15';
      end if;

      v_year := nullif(btrim(coalesce(v_row ->> 'year_level', '')), '')::integer;
      if v_year is not null and (v_year < 1 or v_year > 8) then
        raise exception 'Year level must be between 1 and 8';
      end if;

      if v_status not in ('APPLICANT', 'ADMITTED', 'ACTIVE', 'ON_LEAVE', 'SUSPENDED', 'WITHDRAWN', 'GRADUATED') then
        raise exception 'Invalid status: %', v_status;
      end if;

      if v_major is not null and v_faculty is null then
        select f.faculty into v_faculty
        from (values
          ('Software Engineering', 'Engineering'),
          ('AI & Machine Learning', 'Engineering'),
          ('Cyber Security', 'Engineering'),
          ('Tourism Management', 'Management'),
          ('Business Administration', 'Management'),
          ('Management', 'Management')
        ) as f(major, faculty)
        where lower(f.major) = lower(v_major);
      end if;

      select id into v_user_id
      from public.users
      where lower(email) = v_email
      limit 1;

      if v_user_id is not null then
        if not exists (select 1 from public.users where id = v_user_id and role = 'STUDENT') then
          raise exception 'Email % belongs to a non-student account', v_email;
        end if;

        update public.users
        set full_name = coalesce(nullif(v_full_name, ''), full_name),
            phone = coalesce(v_phone, phone),
            department = coalesce(v_faculty, department)
        where id = v_user_id;
      else
        v_user_id := gen_random_uuid();
        insert into public.users (id, email, full_name, role, department, phone)
        values (v_user_id, v_email, v_full_name, 'STUDENT', v_faculty, v_phone);
      end if;

      select id into v_existing_student
      from public.students
      where user_id = v_user_id;

      insert into public.students (
        user_id, student_id_number, program, year_level, status, batch
      ) values (
        v_user_id,
        coalesce(
          v_student_number,
          'KIT-' || to_char(current_date, 'YY') || '-' ||
            upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 6))
        ),
        v_major,
        v_year,
        v_status,
        v_batch
      )
      on conflict (user_id) do update
      set student_id_number = coalesce(excluded.student_id_number, public.students.student_id_number),
          program = coalesce(excluded.program, public.students.program),
          year_level = coalesce(excluded.year_level, public.students.year_level),
          status = excluded.status,
          batch = excluded.batch;

      if v_existing_student is null then
        v_created := v_created + 1;
      else
        v_updated := v_updated + 1;
      end if;
    exception when others then
      v_errors := v_errors || jsonb_build_object('row', v_index, 'message', sqlerrm);
    end;
  end loop;

  perform set_config('app.student_import', 'off', true);

  return jsonb_build_object(
    'created', v_created,
    'updated', v_updated,
    'failed', jsonb_array_length(v_errors),
    'errors', v_errors
  );
end;
$$;

revoke all on function public.import_students(jsonb) from public;
revoke all on function public.import_students(jsonb) from anonymous;
grant execute on function public.import_students(jsonb) to authenticated;

commit;
