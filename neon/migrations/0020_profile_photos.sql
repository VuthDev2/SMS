-- Profile photos for every account holder (students, lecturers, staff, HOD, admin).
-- The image itself lives in the private object-storage bucket; this column stores
-- the object key so it can be served through short-lived signed URLs.
alter table public.users
  add column if not exists photo_key text;
