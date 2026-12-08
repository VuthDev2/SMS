-- Allow account owners to update their own profile fields.
-- The protect_user_role_change trigger still prevents non-admin role changes.
create policy users_update_own_profile on public.users
  for update to authenticated
  using (id = auth.uid())
  with check (id = auth.uid());

-- Allow administrators (and staff/HOD for account management) to update user records.
create policy users_update_staff on public.users
  for update to authenticated
  using (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'))
  with check (public.current_app_role() in ('ADMIN', 'STAFF', 'HOD'));
