# EDORA — School Management System

Offline-first school management for Windows and Android. Flutter + SQLite, English/বাংলা, light/dark,
no server and no mandatory cloud dependency.

## Run it

```powershell
flutter pub get
flutter run -d windows
```

First launch shows the setup wizard (school identity, administrator account, first academic session).
After that, sign in and use the sidebar (desktop) or the bottom navigation and More sheet (mobile).

## What is inside

- **Records**: students, admissions, guardians, teachers and staff, academics (sessions, classes,
  sections, subjects, grading systems).
- **Operations**: attendance (students + employees, duplicate protection, corrections), examinations,
  marks entry, computed results with report cards, conflict-checked timetable, notices.
- **Finance**: fee categories/structures/discounts, invoice generation, partial payments, receipts,
  payment reversal, expenses, payroll with payslips.
- **Reporting**: PDF report cards, invoices, receipts, payslips, routines and report tables; CSV/Excel
  exports; dashboard aggregates from live data.
- **Data**: `.edubackup` backup/restore with manifest, checksums and validation; CSV student import.
- **Security**: PBKDF2 password hashing, role-based permissions enforced in repositories, audit log.

## Documentation

| Document | Purpose |
|---|---|
| `docs/PROJECT_AUDIT.md` | What existed, design mapping, asset gap |
| `docs/ARCHITECTURE.md` | Layers, modules, data flow, theme/localization |
| `docs/IMPLEMENTATION_PLAN.md` | Milestones and status, known gaps |
| `docs/DATABASE_DESIGN.md` | Schema, constraints, integrity rules |
| `docs/TESTING_STRATEGY.md` | What is tested and what is not |
| `docs/BUILD_GUIDE.md` | Toolchain, build commands, troubleshooting |
| `docs/IMPLEMENTATION_REPORT.md` | Final status: checks run, limits, verification |

## Scripts

`scripts/verify_environment.ps1`, `pub_get.ps1`, `init_platforms.ps1`, `run_tests.ps1`,
`build_windows.ps1`, `build_android.ps1`, `build_all.ps1`.

## Brand assets

The approved boards were supplied as composites, not as standalone logo files. The vector mark in
`lib/shared/widgets/edora_logo.dart` is traced from those boards; drop official files into
`assets/brand/` (see its README) or set the paths in Settings to use them without code changes.

## Tests

```powershell
flutter analyze --no-pub
flutter test
```
