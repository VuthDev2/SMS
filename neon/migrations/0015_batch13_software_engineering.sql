-- Batch 13 academic placement and curriculum.
--
-- Batch 13 is Software Engineering under the Faculty of Engineering and started
-- in 2025. The seven semester subjects recorded in 0014 are attached to the
-- Software Engineering program curriculum so degree progress can use them.

begin;

-- ---------------------------------------------------------------------------
-- 1. Cohort entry year
-- ---------------------------------------------------------------------------

alter table public.students
  add column if not exists entry_year integer;

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'students_entry_year_check' and conrelid = 'public.students'::regclass
  ) then
    alter table public.students
      add constraint students_entry_year_check
      check (entry_year is null or entry_year between 2000 and 2100);
  end if;
end $$;

-- ---------------------------------------------------------------------------
-- 2. Place batch 13 in Software Engineering, Faculty of Engineering, 2025
-- ---------------------------------------------------------------------------

update public.students s
set program = 'Software Engineering',
    program_id = (
      select p.id from public.programs p
      where lower(p.name) = 'software engineering'
      limit 1
    ),
    entry_year = 2025
where s.batch = 13;

update public.users u
set department = 'Engineering',
    department_id = (
      select d.id from public.departments d
      where lower(d.name) = 'software engineering'
      limit 1
    )
where u.role = 'STUDENT'
  and exists (
    select 1 from public.students s
    where s.user_id = u.id and s.batch = 13
  );

-- ---------------------------------------------------------------------------
-- 3. Batch 13 subjects in the Software Engineering curriculum
-- ---------------------------------------------------------------------------

insert into public.degree_requirements (program, course_code, course_name, credits, required)
values
  ('Software Engineering', 'CS203', 'Cryptography & Network Security', 3, true),
  ('Software Engineering', 'AI203', 'Machine Learning',               3, true),
  ('Software Engineering', 'GE103', 'Mathematics',                     3, true),
  ('Software Engineering', 'MG201', 'Project Management',              3, true),
  ('Software Engineering', 'GE104', 'Public Speaking',                 3, true),
  ('Software Engineering', 'SE203', 'Smartphone Application Development', 3, true),
  ('Software Engineering', 'SE204', 'Software Engineering',            3, true)
on conflict (program, course_code) do nothing;

commit;
