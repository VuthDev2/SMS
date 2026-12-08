-- Batch 13 institutional emails: First.surnameYY@kit.edu.kh
--
-- YY is the two-digit entry year (2025 -> 25), e.g. Kry Saravuth becomes
-- Kry.saravuth25@kit.edu.kh. These replace the placeholder student-ID
-- addresses created in 0014.

begin;

update public.users u
set email =
  split_part(u.full_name, ' ', 1) || '.' ||
  lower(regexp_replace(
    btrim(substr(u.full_name, length(split_part(u.full_name, ' ', 1)) + 1)),
    '\s+', '', 'g'
  )) ||
  lpad((coalesce(s.entry_year, 2025) % 100)::text, 2, '0') ||
  '@kit.edu.kh'
from public.students s
where s.user_id = u.id
  and s.batch = 13;

commit;
