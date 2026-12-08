-- Seed KIT academic setup data
-- Programs/majors:
-- Engineering: Software Engineering, AI & Machine Learning, Cyber Security
-- Management: Tourism Management, Business Administration
-- Core subjects: 3 credits; non-core subjects: 1 credit

insert into public.degree_requirements (program, course_code, course_name, credits, required)
values
  -- Software Engineering
  ('Software Engineering', 'SE101', 'Introduction to Software Engineering', 3, true),
  ('Software Engineering', 'SE102', 'Object-Oriented Programming', 3, true),
  ('Software Engineering', 'SE201', 'Data Structures and Algorithms', 3, true),
  ('Software Engineering', 'SE202', 'Database Systems', 3, true),
  ('Software Engineering', 'SE301', 'Web Application Development', 3, true),
  ('Software Engineering', 'SE302', 'Software Testing and Quality', 3, true),
  ('Software Engineering', 'SE401', 'Capstone Project', 3, true),
  ('Software Engineering', 'GE101', 'English for Academic Purposes', 1, false),
  ('Software Engineering', 'GE102', 'Professional Ethics', 1, false),
  -- AI & Machine Learning
  ('AI & Machine Learning', 'AI101', 'Introduction to Artificial Intelligence', 3, true),
  ('AI & Machine Learning', 'AI102', 'Python for Data Science', 3, true),
  ('AI & Machine Learning', 'AI201', 'Machine Learning Fundamentals', 3, true),
  ('AI & Machine Learning', 'AI202', 'Deep Learning', 3, true),
  ('AI & Machine Learning', 'AI301', 'Natural Language Processing', 3, true),
  ('AI & Machine Learning', 'AI302', 'Computer Vision', 3, true),
  ('AI & Machine Learning', 'AI401', 'AI Capstone Project', 3, true),
  ('AI & Machine Learning', 'GE101', 'English for Academic Purposes', 1, false),
  ('AI & Machine Learning', 'GE102', 'Professional Ethics', 1, false),
  -- Cyber Security
  ('Cyber Security', 'CS101', 'Introduction to Cyber Security', 3, true),
  ('Cyber Security', 'CS102', 'Network Fundamentals', 3, true),
  ('Cyber Security', 'CS201', 'Cryptography', 3, true),
  ('Cyber Security', 'CS202', 'Secure Software Development', 3, true),
  ('Cyber Security', 'CS301', 'Digital Forensics', 3, true),
  ('Cyber Security', 'CS302', 'Penetration Testing', 3, true),
  ('Cyber Security', 'CS401', 'Security Capstone Project', 3, true),
  ('Cyber Security', 'GE101', 'English for Academic Purposes', 1, false),
  ('Cyber Security', 'GE102', 'Professional Ethics', 1, false),
  -- Tourism Management
  ('Tourism Management', 'TM101', 'Introduction to Tourism', 3, true),
  ('Tourism Management', 'TM102', 'Tourism Geography', 3, true),
  ('Tourism Management', 'TM201', 'Hospitality Management', 3, true),
  ('Tourism Management', 'TM202', 'Tour Operations', 3, true),
  ('Tourism Management', 'TM301', 'Sustainable Tourism', 3, true),
  ('Tourism Management', 'TM302', 'Tourism Marketing', 3, true),
  ('Tourism Management', 'TM401', 'Tourism Capstone Project', 3, true),
  ('Tourism Management', 'GE101', 'English for Academic Purposes', 1, false),
  ('Tourism Management', 'GE102', 'Professional Ethics', 1, false),
  -- Business Administration
  ('Business Administration', 'BA101', 'Principles of Management', 3, true),
  ('Business Administration', 'BA102', 'Financial Accounting', 3, true),
  ('Business Administration', 'BA201', 'Marketing Management', 3, true),
  ('Business Administration', 'BA202', 'Human Resource Management', 3, true),
  ('Business Administration', 'BA301', 'Operations Management', 3, true),
  ('Business Administration', 'BA302', 'Business Strategy', 3, true),
  ('Business Administration', 'BA401', 'Business Capstone Project', 3, true),
  ('Business Administration', 'GE101', 'English for Academic Purposes', 1, false),
  ('Business Administration', 'GE102', 'Professional Ethics', 1, false)
on conflict (program, course_code) do nothing;

-- Registration period (active)
insert into public.registration_periods (name, start_at, end_at, is_active)
select 'Fall 2026 Registration', now() - interval '7 days', now() + interval '60 days', true
where not exists (
  select 1 from public.registration_periods where name = 'Fall 2026 Registration'
);

-- Classes for Fall 2026
insert into public.classes (course_code, course_name, semester, capacity, credits)
select dr.course_code, dr.course_name, 'Fall 2026', 40, dr.credits
from public.degree_requirements dr
where dr.required = true
on conflict (course_code, semester) do nothing;

-- Prerequisites (examples)
insert into public.course_prerequisites (course_code, prerequisite_code)
values
  ('SE201', 'SE102'),
  ('SE202', 'SE101'),
  ('SE301', 'SE201'),
  ('AI201', 'AI102'),
  ('AI202', 'AI201'),
  ('CS201', 'CS102'),
  ('CS301', 'CS201'),
  ('TM201', 'TM101'),
  ('TM301', 'TM201'),
  ('BA201', 'BA101'),
  ('BA301', 'BA201')
on conflict (course_code, prerequisite_code) do nothing;

-- Seed class schedules for a few classes
insert into public.class_schedule (class_id, schedule_date, time_start, time_end, room)
select c.id, (current_date + interval '1 day')::date, '09:00'::time, '10:30'::time, 'Room 101'
from public.classes c
where c.course_code in ('SE101', 'AI101', 'CS101', 'TM101', 'BA101')
  and c.semester = 'Fall 2026'
  and not exists (select 1 from public.class_schedule s where s.class_id = c.id)
on conflict do nothing;