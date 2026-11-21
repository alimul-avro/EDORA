# EDORA — Implementation and Testing Report

Date: 21 November 2026 · Source: `D:\EDORA` · 95 Dart files, ~22,000 lines.

## 1. Completed modules

| Module | Status | Notes |
|---|---|---|
| Authentication & users | Done | Login, logout, change password, roles, permission catalogue, role editor, audit log |
| Dashboard | Done | All figures from SQL: students, active, staff, today's attendance, collections, outstanding, recent admissions, upcoming exams, activity |
| Students | Done | CRUD, photo path, guardians, class/section, status, archive, profile print payload, CSV import/export, search/filter |
| Admissions | Done | Application, admission number sequence, documents, approval → student creation |
| Guardians | Done | Multiple per student, relation, contacts, primary/emergency flags |
| Teachers & staff | Done | Profiles, employee code, designation/department, joining date, status, subjects, salary structure |
| Academics | Done | Sessions, classes, sections, subjects, class teacher, grading systems, promotion, enrollment history |
| Attendance | Done | Student + employee, four statuses, duplicate prevention, corrections, monthly report |
| Examinations | Done | Types, exams, schedules, marks entry, publish state |
| Results | Done | Computed totals/%/GPA/grade/position, merit order, report cards (A4 PDF), bulk print |
| Fees | Done | Categories, structures, discounts, invoice generation, partial payments, idempotent tokens, reversal, receipts/invoices |
| Expenses | Done | Categories, records, payment method, range filter, summaries |
| Payroll | Done | Salary structures, monthly runs, items, paid state, payslip PDF |
| Timetable | Done | Weekly grid, slots, conflict detection (teacher/class/section/room), printable routine |
| Notices | Done | Audience, category, publish/expiry, pin, print |
| Reports | Done | 10 report kinds, PDF/CSV/Excel export |
| Settings | Done | School identity, brand asset paths, theme, language, numerals, currency, users, audit, about |
| Backup & restore | Done | `.edubackup` with manifest/checksums/attachments, validation, staged restore, history |

## 2. Partially completed / not verified

- **Windows and Android release builds were not produced.** `flutter doctor` on this machine reports:
  Android toolchain missing (`Unable to locate Android SDK`) and Visual Studio missing
  (`Visual Studio not installed; this is necessary to develop Windows apps`).
  `flutter build windows --release` was executed and failed with
  `Unable to find suitable Visual Studio toolchain`. The Android build was executed and stopped with
  `No Android SDK found. Try setting the ANDROID_HOME environment variable.` Neither platform build could
  therefore be produced or launched on this machine.
- **Official logo files were not supplied** (only board composites). The mark is a vector reproduction
  traced from the approved boards, with light/dark/mono variants and an override path
  (`assets/brand/`, Settings). This is a design-asset gap, reported rather than invented.
- **UI was not visually inspected on a device.** No Windows/Android build ran, so layout is verified by
  code and widget tests only.

## 3. Files and architecture

Greenfield build (the workspace contained only the two design boards):

- `lib/core`: constants, theme (tokens, light/dark), localization, formatters/validators, database
  (schema, migrations, migrations v1→v2), security (PBKDF2, permissions), services (settings, audit,
  sequences, backup, export, PDF), router.
- `lib/shared`: models (people, academic, attendance, examination, finance, system, report, dashboard),
  widgets (shell, logo, data grid, form dialog, primitives, charts, quick search, module page).
- `lib/features/*`: one folder per module with `data/` repositories, `domain/` pure logic, and
  `presentation/` screens/providers.
- `test/{unit,database,widget}`, `docs/`, `scripts/`, `assets/{brand,fonts}`.

## 4. Database changes

Single schema converged at **v2**, 38 tables (see `docs/DATABASE_DESIGN.md`). Migrations are additive and
transactional; a newer file is refused rather than downgraded. Foreign keys, unique constraints,
sequences and derived financial status are the invariants that the tests assert.

## 5. Checks actually executed

| Check | Command | Result |
|---|---|---|
| Dependency resolution | `flutter pub get` | Passed (102 packages) |
| Static analysis | `flutter analyze --no-pub` | **0 errors, 0 warnings**; 103 info-level notices (SDK deprecation of `package:flutter/material.dart` in favour of `material_ui`, `prefer_const` hints, deprecated `Radio` group API) |
| Tests | `flutter test` | **59 passed, 0 failed** |
| Windows release | `flutter build windows --release` | **Failed**: no Visual Studio C++ toolchain |
| Android release | `flutter build apk --release` | **Failed**: `No Android SDK found. Try setting the ANDROID_HOME environment variable.` |

Test breakdown: 24 formatting/validation/security unit assertions groups, fee arithmetic, grading and
ranking, plus a 15-case database/integration suite and 5 widget tests.

## 6. Bugs found and fixed during verification

- Audit/`*_by` foreign keys rejected the system actor (`userId = 0`); now stored as `NULL`.
- `Formatters.date` dropped separators for patterns such as `yyyy-MM-dd`; rewritten to substitute tokens
  in place, longest first.
- Backup archive encoding returned a nullable list; guarded.
- Logo painter used 3-argument `quadraticBezierTo` (4 required) — four call sites corrected.
- Students CSV export contained a meaningless conditional expression; replaced with the real encoder.
- Result of `dues` typo, unused imports/fields, and a duplicated `EdoraColors_` local in admissions.

## 7. Known limitations

- Local-only authentication: anyone with file-system access to `edora.db` can read school data. There is
  no encryption at rest and no remote identity provider. Passwords are PBKDF2-HMAC-SHA256, never plain.
- No cloud sync or multi-device concurrent editing (offline-first by requirement).
- Release signing for Android is not configured (no keystore committed).
- PDF output uses embedded Latin + Bangla fonts; complex Bangla shaping depends on the `pdf` package's
  text layout and was not proof-read on paper.
- One payment belongs to one invoice; splitting a payment across invoices is not exposed.
- Attendance/result bulk import is limited to students (CSV); marks are entered in the UI.

## 8. Compiling on another PC

1. Install Flutter (stable 3.22+), the Visual Studio 2022 C++ workload and, for Android, Android
   Studio/SDK + JDK 17.
2. Copy the project folder (no absolute paths are stored in source or scripts).
3. `flutter pub get`
4. `flutter analyze --no-pub` and `flutter test` to confirm the baseline.
5. `flutter build windows --release` and/or `flutter build apk --release`, or run
   `scripts\build_all.ps1`.
6. If `windows/` or `android/` is missing, run `scripts\init_platforms.ps1` first.

Detailed steps and troubleshooting: `docs/BUILD_GUIDE.md`.
