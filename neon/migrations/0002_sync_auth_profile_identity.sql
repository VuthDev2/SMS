create or replace function public.sync_user_profile_identity()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_email text;
  v_name text;
begin
  if auth.uid() is not null and auth.uid() is distinct from new.id then
    raise exception 'A user profile can only be created for the signed-in account';
  end if;

  select email, name into v_email, v_name
  from neon_auth."user"
  where id = new.id;

  if not found then
    raise exception 'The Neon Auth account was not found';
  end if;

  new.email := v_email;
  new.full_name := coalesce(nullif(v_name, ''), new.full_name, '');
  return new;
end;
$$;

create trigger sync_user_profile_identity
  before insert on public.users
  for each row execute function public.sync_user_profile_identity();
