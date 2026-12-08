-- Demo accounts (password for all: Demo123!)
-- student.demo@kit.edu, student2.demo@kit.edu, lecturer.demo@kit.edu, staff.demo@kit.edu, admin.demo@kit.edu

insert into public.users (id, email, full_name, role, department, is_active) values
('715f9172-4e07-47c9-b7a3-adfa45968cc7','student.demo@kit.edu','Demo Student','STUDENT','Software Engineering',true),
('cb012842-265b-494d-8431-43318c91cad2','student2.demo@kit.edu','Demo Student 2','STUDENT','AI & Machine Learning',true),
('7565c7f3-f021-43f9-8bda-f8adad1a69a9','lecturer.demo@kit.edu','Demo Lecturer','LECTURER','Software Engineering',true),
('020b280c-3a61-4aad-81e5-8dcbd6141804','staff.demo@kit.edu','Demo Staff','STAFF','Management',true),
('4d1b9499-434a-4e47-9301-820c67c335c6','admin.demo@kit.edu','Demo Admin','ADMIN',null,true)
on conflict (id) do update set role=excluded.role, full_name=excluded.full_name;

insert into public.students (user_id, student_id_number, program, year_level, status) values
('715f9172-4e07-47c9-b7a3-adfa45968cc7','KIT-26-0001','Software Engineering',2,'ACTIVE'),
('cb012842-265b-494d-8431-43318c91cad2','KIT-26-0002','AI & Machine Learning',1,'ACTIVE')
on conflict (user_id) do nothing;

insert into public.lecturers (user_id, department) values
('7565c7f3-f021-43f9-8bda-f8adad1a69a9','Software Engineering')
on conflict (user_id) do nothing;

update public.classes
set lecturer_id = (select id from public.lecturers where user_id = '7565c7f3-f021-43f9-8bda-f8adad1a69a9')
where course_code like 'SE%' and semester = 'Fall 2026';

insert into public.class_enrollments (class_id, student_id, status)
select c.id, s.id, 'ENROLLED'
from public.classes c cross join public.students s
where c.course_code = 'SE101' and c.semester = 'Fall 2026'
  and s.user_id = '715f9172-4e07-47c9-b7a3-adfa45968cc7'
on conflict (class_id, student_id) do nothing;

insert into public.course_grades (class_id, student_id, score, max_score, letter_grade, entered_by)
select c.id, s.id, 85, 100, 'B', '7565c7f3-f021-43f9-8bda-f8adad1a69a9'::uuid
from public.classes c cross join public.students s
where c.course_code = 'SE101' and c.semester = 'Fall 2026'
  and s.user_id = '715f9172-4e07-47c9-b7a3-adfa45968cc7'
on conflict (class_id, student_id) do nothing;