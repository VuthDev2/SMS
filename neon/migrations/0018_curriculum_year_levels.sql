-- Curriculum year levels (1-4) for degree requirements.
--
-- A requirement now sits in a study year so Academic Setup can present the
-- program curriculum year by year. Existing rows are placed by the course
-- level digit in their code (SE101 -> year 1, SE201 -> year 2, and so on),
-- which is the convention the seeded catalog already follows.

begin;

alter table public.degree_requirements
  add column if not exists year_level integer;

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'degree_requirements_year_check'
      and conrelid = 'public.degree_requirements'::regclass
  ) then
    alter table public.degree_requirements
      add constraint degree_requirements_year_check
      check (year_level is null or year_level between 1 and 4);
  end if;
end $$;

update public.degree_requirements
set year_level = least(4, greatest(1, coalesce((regexp_match(course_code, '[0-9]'))[1]::integer, 1)))
where year_level is null;

create index if not exists degree_requirements_program_year_idx
  on public.degree_requirements (program, year_level);

commit;
