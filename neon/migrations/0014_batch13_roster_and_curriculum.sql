-- Batch 13: semester subject list and student roster.
--
-- Adds the seven subjects from the batch 13 semester result sheet to the course
-- catalog (attached to their faculty department) and imports the 18 students on
-- that sheet as batch 13.
--
-- The source sheet has no email addresses, so each student gets the
-- institutional address First.surnameYY@kit.edu.kh (YY = entry year, 2025 -> 25).
--
-- The migration is idempotent: courses use ON CONFLICT on (institution_id, code)
-- and students are matched by email, so re-running it updates instead of
-- duplicating.

begin;

-- ---------------------------------------------------------------------------
-- 1. Batch 13 subjects in the course catalog
-- ---------------------------------------------------------------------------

insert into public.courses (institution_id, department_id, code, title, credits)
select i.id, d.id, c.code, c.title, c.credits
from public.institutions i
left join (values
  ('CS203', 'Cryptography & Network Security', 'CYBR', 3),
  ('AI203', 'Machine Learning',               'AIML', 3),
  ('GE103', 'Mathematics',                     null,  3),
  ('MG201', 'Project Management',              'MGMT', 3),
  ('GE104', 'Public Speaking',                 null,  3),
  ('SE203', 'Smartphone Application Development', 'SWE', 3),
  ('SE204', 'Software Engineering',            'SWE',  3)
) as c(code, title, department_code, credits) on true
left join public.departments d on d.code = c.department_code
where i.code = 'KIT'
  and c.code is not null
on conflict (institution_id, code) do nothing;

-- ---------------------------------------------------------------------------
-- 2. Batch 13 roster
-- ---------------------------------------------------------------------------

-- The identity trigger normally requires a Neon Auth account. Roster records
-- are created ahead of sign-up, exactly like the import RPC does.
select set_config('app.student_import', 'on', true);

create temporary table batch13_roster (
  student_id_number text primary key,
  full_name text not null,
  email text not null
) on commit drop;

insert into batch13_roster (student_id_number, full_name, email)
select
  r.student_id_number,
  r.full_name,
  split_part(r.full_name, ' ', 1) || '.' ||
    lower(regexp_replace(
      btrim(substr(r.full_name, length(split_part(r.full_name, ' ', 1)) + 1)),
      '\s+', '', 'g'
    )) || '25@kit.edu.kh'
from (values
    ('1702250012', 'Kry Saravuth'),
    ('1702250017', 'Lim Potkolbotey'),
    ('1702250018', 'Long Mengchheang'),
    ('1702250024', 'So Sereysokbotra'),
    ('1702250028', 'Tes Sothyroth'),
    ('1702250002', 'Chim Lina'),
    ('1702250030', 'Yean Sreymom'),
    ('1702250020', 'Noeun Tithearin'),
    ('1702250026', 'Sot Chulsa'),
    ('1702250027', 'Srun Chankhemara'),
    ('1702250007', 'Khemrak Pasey'),
    ('1702250025', 'Sokha Marady'),
    ('1702250006', 'Hong Thanbrathna'),
    ('1702250029', 'Vy Seoul'),
    ('1702250005', 'Hok Borat'),
    ('1702250019', 'Mom Sothireak'),
    ('1702250022', 'Ro Arthiphu'),
    ('1702250014', 'Lav Vimean')
) as r(student_id_number, full_name);

insert into public.users (id, email, full_name, role, is_active)
select gen_random_uuid(), b.email, b.full_name, 'STUDENT', true
from batch13_roster b
where not exists (
  select 1 from public.users u where lower(u.email) = lower(b.email)
);

update public.users u
set full_name = b.full_name
from batch13_roster b
where lower(u.email) = lower(b.email)
  and u.full_name is distinct from b.full_name;

insert into public.students (user_id, student_id_number, status, batch)
select u.id, b.student_id_number, 'ACTIVE', 13
from batch13_roster b
join public.users u on lower(u.email) = lower(b.email)
on conflict (user_id) do update
set student_id_number = excluded.student_id_number,
    batch = excluded.batch,
    status = 'ACTIVE';

select set_config('app.student_import', 'off', true);

commit;
