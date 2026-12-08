-- 0021_department_descriptions.sql
-- Add an optional description column to departments so staff offices (and
-- any other unit) can document their responsibilities. Office records
-- themselves are managed through the Registrar UI rather than seeded here.
-- Idempotent: safe to re-run.

alter table public.departments
  add column if not exists description text;
