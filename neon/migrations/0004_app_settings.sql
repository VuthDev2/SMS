create table if not exists public.app_settings (
  key text primary key,
  value text not null,
  updated_at timestamptz not null default now(),
  updated_by uuid references public.users(id)
);

insert into public.app_settings (key, value) values
  ('attendance_threshold', '75'),
  ('session_timeout_minutes', '30'),
  ('attendance_edit_lock_hours', '24')
on conflict (key) do nothing;

alter table public.app_settings enable row level security;

create policy app_settings_select_all on public.app_settings
  for select to authenticated using (true);
create policy app_settings_manage_staff on public.app_settings
  for all to authenticated
  using (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'))
  with check (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'));

grant select on public.app_settings to authenticated;
grant insert, update, delete on public.app_settings to authenticated;

-- Recreate attendance_reports view using configurable threshold.
create or replace view public.attendance_reports
with (security_invoker = true)
as
select
  md5(e.student_id::text || ':' || c.id::text)::uuid as id,
  e.student_id,
  c.id as class_id,
  count(sched.id)::integer as total_classes,
  count(a.id) filter (where a.status in ('PRESENT', 'LATE'))::integer as attended,
  count(a.id) filter (where a.status = 'ABSENT')::integer as absent,
  count(a.id) filter (where a.status = 'LATE')::integer as late,
  case
    when count(sched.id) = 0 then 100::numeric
    else round(
      count(a.id) filter (where a.status in ('PRESENT', 'LATE'))::numeric
      * 100 / count(sched.id), 2
    )
  end as percentage,
  case
    when count(sched.id) = 0 then 'OK'
    when count(a.id) filter (where a.status in ('PRESENT', 'LATE'))::numeric
      * 100 / count(sched.id) >= coalesce((select value::numeric from public.app_settings where key = 'attendance_threshold'), 75) then 'OK'
    when count(a.id) filter (where a.status in ('PRESENT', 'LATE'))::numeric
      * 100 / count(sched.id) >= 60 then 'AT_RISK'
    else 'CRITICAL'
  end as status
from public.class_enrollments e
join public.classes c on c.id = e.class_id
left join public.class_schedule sched
  on sched.class_id = c.id and sched.schedule_date <= current_date
left join public.attendance a
  on a.class_schedule_id = sched.id and a.student_id = e.student_id
where e.status = 'ENROLLED'
group by e.student_id, c.id;
