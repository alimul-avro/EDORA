# EDORA — Database Design

Engine: SQLite (bundled `sqlite3` via `sqflite` on Android, `sqflite_common_ffi` on Windows and tests).
Single file `edora.db`, WAL journal, `PRAGMA foreign_keys = ON` set on every connection.

## Migrations

| Version | Content |
|---|---|
| 1 | Core schema: people, academics, attendance, examinations, finance, notices, system |
| 2 | System tables and indexes added for settings, sequences, audit, backups and salary structures |

`AppMigrations.currentVersion` is the single source of truth. `onCreate` runs the full schema and seeds
roles, grading scales, fee categories, exam types and settings; `onUpgrade` applies each step in order
inside a transaction, so existing rows survive. `onDowngrade` refuses to open a file created by a newer
build instead of deleting it (data protection over convenience).

## Tables

**Identity & system** — `users`, `roles`, `app_settings`, `counters`, `audit_logs`, `backups`.

**People** — `students`, `guardians`, `student_guardians`, `employees`, `employee_subjects`,
`salary_structures`.

**Academics** — `academic_sessions`, `classes`, `sections`, `subjects`, `section_teachers`,
`enrollments`.

**Admissions** — `admission_applications`.

**Attendance** — `student_attendance`, `employee_attendance`.

**Examinations** — `exam_types`, `examinations`, `exam_schedules`, `grading_systems`, `grade_scales`,
`results`.

**Finance** — `fee_categories`, `fee_structures`, `fee_invoices`, `fee_payments`, `fee_discounts`,
`expense_categories`, `expenses`, `payroll_runs`, `payroll_items`.

**Operations** — `timetable_slots`, `notices`.

## Integrity rules

1. **Money is stored as REAL rounded to 2 decimals at write time** and always recomputed from source
   rows inside the same transaction (`fee_invoices.paid_amount` = Σ non-reversed payments).
2. **Duplicate payments**: `fee_payments.client_token` is `UNIQUE`; the repository also checks the token
   inside the transaction, so a double tap or a retried request cannot record two payments.
3. **No overpayment**: the payable is `amount - discount + fine`; a payment that would exceed the
   outstanding balance is rejected before insert.
4. **Invoice status is derived**, never typed: `paid` / `partial` / `due` / `cancelled` come from
   `FeeCalculator.statusFor`.
5. **Student deletion**: students are archived (`status = 'archived'`), never hard-deleted, so invoices,
   payments, attendance and results keep their foreign keys and the financial history stays intact.
6. **Promotion** writes a new `enrollments` row for the target session/class instead of editing the old
   one, preserving academic history per session.
7. **Attendance** has `UNIQUE(student_id, date)` and `UNIQUE(employee_id, date)`; re-saving the same day
   is treated as a correction and needs `attendance.correct` (or an explicit correction flag used by the
   UI after confirmation).
8. **Results** are keyed by `(exam_id, student_id, subject_id)` and reference the examination, which
   belongs to a session, so a result can never drift to another academic year.
9. **Invoice uniqueness**: one invoice per student + fee category + period label, which makes bulk
   generation idempotent (skips existing rows).
10. **Sequences** (invoice, receipt, admission, student UID, employee code) are allocated through the
    `counters` table inside the same transaction, preventing duplicate human-readable numbers.
11. **Audit stamps** on `*_by` columns are nullable foreign keys to `users`; system/background actions
    store `NULL` rather than an invalid id (`AuthContext.userIdOrNull`).
12. **Permissions** are stored as a JSON array of stable codes on `roles.permissions` and enforced in
    repositories with `AuthContext.require`, in addition to route guards and hidden buttons.

## Indexes

Indexes cover every foreign key used by list screens and reports: students by class/section/status,
enrollments by session/class/section, attendance by date and person, invoices by student/status/due date,
payments by invoice/date, results by exam/student, audit by creation time.

## Backup

`.edubackup` is a ZIP archive containing `database.sqlite`, `manifest.json` (format version, app and
schema versions, created-at, per-file SHA-256, table row counts, attachment count) and `attachments/…`.
Parsing verifies the manifest version, schema compatibility and every checksum before anything is
restored. Restore writes a staged file and is applied at next start, so the live database is never
overwritten while a connection is open.
