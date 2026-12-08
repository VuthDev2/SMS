# SALMS Technical Guide

SALMS is a Next.js student management system backed by Neon Postgres, Neon Managed Auth, the Neon Data API, and a private Neon Object Storage bucket.

## Run locally

```bash
npm install
npm run dev
```

Open `http://localhost:3000`. This Neon project starts with a fresh application database; there are no seeded demo accounts or imported Supabase users.

The Neon CLI populates database, Auth, and Data API variables. Deploying `neon.ts` also creates the private `leave-documents` bucket and pulls its S3 credentials:

```bash
neon deploy
```

Set `NEON_AUTH_COOKIE_SECRET` to a random secret of at least 32 characters (for example, generate one with `openssl rand -base64 32`). Set the public Data API URL to the Neon branch URL. Browser authentication is sent through the app's same-origin `/api/auth` proxy so Neon Auth can set the session cookies used by Next.js:

```dotenv
NEXT_PUBLIC_NEON_DATA_API_URL=<Neon Data API URL>
```

Keep database passwords, the Auth cookie secret, and `AWS_SECRET_ACCESS_KEY` on the server. Do not prefix them with `NEXT_PUBLIC_`.

## Database setup

The baseline migration creates all application tables, indexes, functions, attendance reporting, and Data API grants/RLS policies. Apply it once to a fresh Neon branch using the direct connection:

```bash
neon psql main -- -1 -v ON_ERROR_STOP=1 -f neon/migrations/0001_student_management.sql
neon psql main -- -1 -v ON_ERROR_STOP=1 -f neon/migrations/0002_sync_auth_profile_identity.sql
```

Run both migrations once, in order, on a fresh branch. The second migration validates profile email/name against the signed-in Neon Auth account. The app's browser-facing Supabase-compatible client is `@neon/neon-js/supabase`; it communicates with the Neon Data API. Every exposed application table has RLS enabled, and the `anonymous` role can only submit pending admissions applications.

After applying the existing migrations through `0008_requests.sql`, apply the academic setup and request workflow migration:

```bash
neon psql main -- -1 -v ON_ERROR_STOP=1 -f neon/migrations/0009_admin_setup_and_workflows.sql
```

This seeds the Computer Science degree requirements and installs the registration-period, schedule-conflict, and request-status notification functions/triggers.

Finally, apply the institutional foundation migration:

```bash
neon psql main -- -1 -v ON_ERROR_STOP=1 -f neon/migrations/0012_institutional_foundation.sql
```

It is additive and safe to re-run. It adds the institution/faculty/department/program/term/course models, links the existing text columns to them, backfills the current data, normalizes roles into `user_roles`, and hardens the audit trail. Student lifecycle statuses become `APPLICANT`, `ADMITTED`, `ACTIVE`, `ON_LEAVE`, `SUSPENDED`, `WITHDRAWN`, `GRADUATED`; rows previously marked `INACTIVE` are migrated to `WITHDRAWN`.

After applying the existing migrations through `0023_academic_setup_admin_only.sql`, install the internship evaluation table and its student/staff access policies:

```bash
neon psql main -- -1 -v ON_ERROR_STOP=1 -f neon/migrations/0024_internship_results.sql
```

Students see published internship scores in a separate section on `/dashboard/grades`; authorized staff use `/dashboard/internship-results` to draft and publish evaluations.

### First administrator

1. Register an account at `/auth/signup`.
2. Sign in once so the app creates the account's `public.users` profile.
3. Promote that account from a direct Neon SQL connection:

```sql
UPDATE public.users
SET role = 'ADMIN'
WHERE email = 'admin@example.edu';
```

Only administrators can change roles through the application. Do not give a role choice to public signup.

## Student management workflows

- Applicants submit `/admissions/apply`; staff review applications from the Admissions screen.
- An accepted applicant can register using the same email address. Their student profile is created when they first sign in. If the account already exists, accepting the application creates the profile then.
- Staff manage students, course offerings, enrollment, and fee invoices. Lecturers manage grades and attendance for assigned classes. Students view their own grades, fees, and attendance.
- Staff maintain institutional reference data in `/dashboard/registrar`: institutions, faculties, academic terms (including which term is current), departments, and the course catalogue. The workspace is scoped to one institution at a time, and only administrators can create or change institutions. Exactly one term per institution can be current; setting a term current clears the previous one.
- Fee payments are recorded manually; the app does not process online payments.
- Students submit leave requests. Staff and assigned lecturers review them.
- Medical/supporting documents are uploaded through an authenticated server route to the private Neon bucket. Files are limited to PDF, JPEG, PNG, or WebP up to 5 MB. The database stores object keys, and authorized viewers receive short-lived signed URLs.

## Authentication

Neon Managed Auth provides email/password authentication. The app preserves the existing Supabase-style auth call shapes through Neon's compatibility SDK. Password hashes and sessions from Supabase cannot be migrated; users must create new accounts.

The root `proxy.ts` protects dashboard routes, while API handlers verify sessions and rely on PostgreSQL authorization for data access. Authenticated access to the Data API is controlled by Postgres grants and RLS policies; never disable RLS on an exposed application table.

## Main database tables

| Table | Purpose |
|---|---|
| `users` | App profile, role, and contact details, keyed by Neon Auth UUID |
| `students`, `lecturers` | Student and lecturer profiles |
| `student_applications` | Public admissions submissions and staff decisions |
| `classes`, `class_schedule`, `class_enrollments` | Course offerings, meetings, and enrollment |
| `attendance`, `attendance_reports` | Attendance entries and a derived report view |
| `course_grades` | Lecturer-managed student grades |
| `internship_results` | Staff-managed evaluations; only published results are visible to the student concerned |
| `fee_invoices`, `fee_payments` | Charges and manually recorded payments |
| `leave_requests`, `leave_attachments` | Leave workflow and private document metadata |
| `notifications` | User notifications |
| `institutions`, `faculties`, `departments`, `programs` | Institutional hierarchy |
| `academic_terms`, `courses` | Term calendar and course catalog |
| `user_roles` | Scoped role grants (institution, faculty, department, program, offering) |
| `role_permissions` | Permission matrix, mirrored by `lib/rbac.ts` |
| `audit_log` | Append-only audit trail |

## Roles and authorization

`users.role` remains the primary role used by row-level security, but it is now derived: `user_roles` is the grant history, and `public.sync_primary_role_from_user_roles()` sets `users.role` to the highest-privilege active grant (ADMIN > HOD > STAFF > LECTURER > STUDENT). Grants are managed with administrator-only functions:

```sql
select public.grant_user_role('<user id>', 'LECTURER', 'DEPARTMENT', '<department id>');
select public.revoke_user_role('<user_roles id>');
```

A user always keeps at least one active role. UI checks use `lib/rbac.ts`; database checks can use `public.has_role('HOD')` and `public.has_permission('fees:view')`, backed by `role_permissions`. The seed in `0012` is the source of truth for the matrix, so add a migration whenever permissions change.

The audit trail is written only by security-definer triggers. Clients may read it, but inserts, updates, and deletes are revoked, and a trigger rejects any attempt to rewrite history.

## Deployment

Configure the Neon Auth URL, Data API URL, `NEON_AUTH_COOKIE_SECRET`, and required Neon Object Storage `AWS_*` variables in the hosting provider. Keep all credentials server-only. Configure a custom SMTP provider before production email verification or password-reset links; Neon Auth's development mail setup is not intended for production.

## Useful checks

```bash
npx tsc --noEmit --incremental false
npm run build
npx playwright install chromium
npm run test:e2e
neon status
neon buckets list
```

Authenticated Playwright smoke tests require a dedicated student test account in `E2E_STUDENT_EMAIL` and `E2E_STUDENT_PASSWORD`. Transcript verification also requires `E2E_TRANSCRIPT_CODE`. The leave-submission test creates a leave request, so use a non-production test account. Without these values, only public-page accessibility and preference tests run.
