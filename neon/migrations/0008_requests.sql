create table if not exists public.student_requests (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students(id) on delete cascade,
  request_type text not null,
  description text not null,
  status text not null default 'PENDING'
    check (status in ('PENDING', 'APPROVED', 'REJECTED', 'COMPLETED')),
  reviewed_by uuid references public.users(id) on delete set null,
  reviewed_at timestamptz,
  resolution text,
  created_at timestamptz not null default now()
);

alter table public.student_requests enable row level security;

grant select, insert, update, delete on public.student_requests to authenticated;

create policy requests_select_permitted on public.student_requests for select to authenticated
  using (
    student_id in (select id from public.students where user_id = auth.uid())
    or public.current_app_role() in ('ADMIN', 'STAFF', 'HOD')
  );
create policy requests_insert_own on public.student_requests for insert to authenticated
  with check (student_id in (select id from public.students where user_id = auth.uid()) and status = 'PENDING');
create policy requests_review_staff on public.student_requests for update to authenticated
  using (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'))
  with check (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'));
