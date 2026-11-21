# EDORA — Testing Strategy

## Layers

| Layer | Location | What it proves |
|---|---|---|
| Unit | `test/unit` | Pure logic: formatting, money arithmetic, grading, ranking, validation, hashing, permissions |
| Database / integration | `test/database` | Real SQLite schema: constraints, transactions, duplicate prevention, full school workflow, backup archive |
| Widget | `test/widget` | Shared components render and respond to input |

There is no mocking of SQLite. Database tests open an in-memory database through
`sqflite_common_ffi`, run the production migrations, and exercise the production repositories.

## How tests run

```powershell
flutter analyze --no-pub
flutter test
```

`flutter test` uses the Flutter test runner; the database suite calls `AppDatabase.initFfi()` so the
same `sqflite_common_ffi` engine used on Windows desktop backs the tests.

## Unit coverage

- **Formatting** (`test/unit/formatters_test.dart`): Bangla ↔ ASCII digits, Indian vs western grouping,
  Bangla numerals in numbers/dates, BDT and non-BDT currency, percentages, date patterns, weekday labels,
  byte sizes, tolerant date parsing (ISO, `dd/MM/yyyy`, Bangla digits).
- **Fee arithmetic** (`fee_calculator_test.dart`): payable = amount − discount + fine, rounding to paisa,
  non-negative balance, derived invoice status, monthly/annual/one-time period labels, due-date clamping
  (including leap February), overpayment guard.
- **Results** (`results_test.dart`): configurable scale lookup, GPA per subject, overall grade, absent
  handling, fail-capped GPA, empty sheet, position ties, pass rate, average, grade distribution ordering.
- **Security** (`security_test.dart`): PBKDF2 verification, per-hash salt, plain-text never stored,
  amount/phone/email/password validators, permission checks with a restricted teacher actor.

## Database / integration coverage

`test/database/workflow_test.dart` runs one end-to-end scenario plus focused cases:

1. Schema version equals `AppMigrations.currentVersion`; `PRAGMA foreign_keys` is on; expected tables exist.
2. Create session → class → section → subject → student (with guardian enrollment).
3. Unique constraint: two sections with the same name in one class are rejected.
4. Foreign key: an orphan `grade_scales` row is rejected by SQLite.
5. Student archive keeps the invoice and its student link (financial history preserved).
6. Attendance: first save succeeds; a second save by a role without `attendance.correct` is refused;
   a permitted correction changes present → late; monthly summary counts statuses.
7. Examination: schedule two subjects, enter marks, compute totals/percentage/grade/position; marks above
   the full mark are rejected.
8. Fees: invoice generation is idempotent per student/category/period; payment updates balance and status;
   duplicate client token and overpayment are rejected; reversal restores the balance; summary totals.
9. Backup: `.edubackup` build → parse round-trip with checksums and attachments; random bytes are
   rejected as corrupted.

## Widget coverage

`test/widget/widgets_test.dart`: initials avatar, button busy/disabled state and tap callback, status
badge colours, empty state action, metric card content.

## What is not covered, and why

- **Windows/Android golden screenshots and platform channel behaviour**: no Windows C++ toolchain or
  Android SDK on the build machine.
- **PDF pixel output**: the PDF services are exercised by code paths and the report card/invoice/receipt
  builders are compiled, but visual PDF inspection was not automated.
- **Full sign-in flow through the UI**: covered at the repository/permission level; an end-to-end login
  widget test would need a seeded database with a real password hash at test cost.
- **Concurrency**: single-user offline database; WAL is enabled but multi-process access is not a
  supported scenario.

## Adding tests

- Pure logic → `test/unit`, no widgets or database.
- Anything touching SQL → `test/database`, open with
  `AppDatabase.open(inMemory: true, factory: databaseFactoryFfi)` and close in `tearDown`.
- Use `AuthContext.system()` for unrestricted setup, and a restricted `AuthContext` to prove that a
  permission check fails where it should.
