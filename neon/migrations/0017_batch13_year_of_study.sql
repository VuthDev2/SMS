-- Batch 13's year of study is recorded as the year 2025 (students.entry_year,
-- set in 0015), not as a numeric year level.

update public.students
set year_level = null
where batch = 13;
