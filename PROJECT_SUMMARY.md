# SALMS Project Summary

SALMS is a Next.js student management system for admissions, student records, courses and enrollment, grades, manual fee payments, attendance, and leave requests.

## Technology

- Next.js 16, React 19, and TypeScript
- Neon Postgres and Neon Managed Auth
- Neon Data API with PostgreSQL Row-Level Security
- Private Neon Object Storage for leave documents

## Current implementation

- Public student application submission and staff admissions review
- Student and lecturer profiles, course offerings, and enrollment
- Lecturer-managed grades and attendance
- Student attendance reports, fees, and leave history
- Staff-managed fee invoices and manual payments
- Private supporting-document upload and short-lived signed viewing links
- Role-based dashboard navigation and database access policies

## Fresh-start notes

The Neon project is configured for a fresh start. No Supabase users or application records were imported, and no demo credentials are seeded. Existing Supabase password hashes and sessions are not portable; users need to register again.

Neon migrations are maintained in `neon/migrations/`. Setup, initial administrator promotion, environment variables, and local development steps are in `TECHNICAL_GUIDE.md`.

## Remaining production work

- Configure production SMTP and trusted domains for Neon Auth.
- Complete end-to-end account and role-specific workflow smoke tests on the deployment domain.
- Add institution-specific seed data and policies only after confirming the intended operational rules.
- Review application data retention and privacy requirements before production use.
