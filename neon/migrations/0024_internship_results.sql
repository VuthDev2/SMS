create table if not exists public.internship_results (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students(id) on delete cascade,
  internship_title text not null check (length(btrim(internship_title)) between 1 and 120),
  organization text not null check (length(btrim(organization)) between 1 and 160),
  term text,
  score numeric(6, 2) not null check (score between 0 and 100),
  letter_grade text check (letter_grade is null or length(btrim(letter_grade)) between 1 and 12),
  feedback text,
  evaluated_on date not null default current_date,
  status text not null default 'DRAFT' check (status in ('DRAFT', 'PUBLISHED')),
  evaluated_by uuid references public.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists internship_results_student_status_idx
  on public.internship_results (student_id, status, evaluated_on desc);

alter table public.internship_results enable row level security;

grant select, insert, update, delete on public.internship_results to authenticated;

drop policy if exists internship_results_select_permitted on public.internship_results;
create policy internship_results_select_permitted on public.internship_results
  for select to authenticated
  using (
    public.current_app_role() in ('ADMIN', 'STAFF', 'HOD')
    or (
      status = 'PUBLISHED'
      and student_id in (select id from public.students where user_id = auth.uid())
    )
  );

drop policy if exists internship_results_insert_staff on public.internship_results;
create policy internship_results_insert_staff on public.internship_results
  for insert to authenticated
  with check (
    public.current_app_role() in ('ADMIN', 'STAFF', 'HOD')
    and evaluated_by = auth.uid()
  );

drop policy if exists internship_results_update_staff on public.internship_results;
create policy internship_results_update_staff on public.internship_results
  for update to authenticated
  using (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'))
  with check (
    public.current_app_role() in ('ADMIN', 'STAFF', 'HOD')
    and evaluated_by = auth.uid()
  );

drop policy if exists internship_results_delete_staff on public.internship_results;
create policy internship_results_delete_staff on public.internship_results
  for delete to authenticated
  using (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'));

drop trigger if exists audit_internship_results on public.internship_results;
create trigger audit_internship_results
  after insert or update or delete on public.internship_results
  for each row execute function public.log_audit_change();

delete from public.role_permissions
where role = 'STUDENT' and permission = 'internship-results:view';

insert into public.role_permissions (role, permission) values
  ('STAFF', 'internship-results:view'),
  ('HOD', 'internship-results:view'),
  ('ADMIN', 'internship-results:view')
on conflict (role, permission) do nothing;
