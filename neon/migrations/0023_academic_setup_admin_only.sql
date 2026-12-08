-- Remove academic-setup permission from staff and HOD (only admins manage academic setup/curriculum).
delete from public.role_permissions
where permission = 'academic-setup:view'
  and role in ('STAFF', 'HOD');

-- Restrict degree requirement and registration period management to administrators only.
drop policy if exists degree_req_manage_staff on public.degree_requirements;
create policy degree_req_manage_staff on public.degree_requirements
  for all to authenticated
  using (public.current_app_role() = 'ADMIN')
  with check (public.current_app_role() = 'ADMIN');

drop policy if exists reg_periods_manage_staff on public.registration_periods;
create policy reg_periods_manage_staff on public.registration_periods
  for all to authenticated
  using (public.current_app_role() = 'ADMIN')
  with check (public.current_app_role() = 'ADMIN');
