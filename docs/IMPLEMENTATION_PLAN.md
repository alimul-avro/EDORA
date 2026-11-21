# EDORA — Implementation Plan

Status legend: **Done** = database-backed, reachable from navigation, permissions enforced in the data layer.
**Partial** = working core with a documented gap.

## Milestone 0 — Audit and design mapping
- Audited the empty workspace and the two approved boards (Step 1 brand, Step 2 UI/UX).
- Recorded the asset gap: only board composites were supplied, no standalone SVG/PNG/app-icon files.
  The mark is reproduced as a vector (`EdoraMarkPainter`) traced from board geometry, and an official
  file can be dropped into `assets/brand/` or set in Settings without a code change.
- See `docs/PROJECT_AUDIT.md` §4 for the exact gap statement.

## Milestone 1 — Foundation (Done)
- Material 3 theme, light + dark, tokens from the approved palette (`#0F2858`, `#14B8A6`, `#10B981`,
  `#F8FAFC`, `#1E293B`, `#334155`, `#16A34A`, `#CABA04`, `#DC2626`, `#0284C7`).
- Inter (Latin) + Niramit (localised) typography; HindSiliguri/NotoSansBengali embedded for Bangla PDFs.
- Bilingual `AppLocalizations` with `context.tr`, `Formatters` with Bangla numerals, lakh/crore grouping
  and configurable currency/date pattern.
- GoRouter route table with permission redirects; `AppShell` with desktop sidebar and mobile bottom
  navigation + More sheet.
- Shared components: `ModulePage`, `PanelCard`, `EdoraDataGrid`, `EdoraFormDialog` (declarative fields),
  buttons, badges, metric cards, empty/loading/error states, confirm and toast helpers, charts.
- SQLite foundation: single schema, `AppMigrations` v1→v2, `foreign_keys=ON`, WAL, repository/service
  composition root in `lib/core/repositories.dart`.

## Milestone 2 — Core records (Done)
Students (list, form, CSV import/export, profile with four tabs, archive), admissions (application →
approval → student creation, admission number sequence), guardians (multiple per student, primary and
emergency contact), teachers/staff with subjects, class/section assignment and salary structure,
academics (sessions, classes, sections, subjects, grading systems, promotion, enrollment history).

## Milestone 3 — Academic operations (Done)
Attendance for students and employees with present/absent/late/leave, duplicate detection, correction
permission and monthly summary; examinations with types, schedules, marks entry, configurable grading;
results computed from marks (totals, %, GPA, grade, fail cap, ranking) with printable report cards;
timetable with teacher/class/section conflict detection and printable routine.

## Milestone 4 — Finance (Done)
Fee categories, class fee structures, discounts/scholarships, bulk invoice generation (idempotent per
student/category/period), partial payments, overpayment guard, idempotent payment tokens, reversal,
receipt/invoice PDFs, collection and outstanding summaries; expenses with categories and reporting;
payroll runs from salary structures with allowances/deductions, payment status and payslip PDFs.

## Milestone 5 — Communication and reporting (Done)
Notices with audience, category, publish/expiry and print; dashboard aggregates from live SQL;
report centre with 10 report kinds and PDF/CSV/Excel export.

## Milestone 6 — Data management (Done)
`.edubackup` archives (manifest, per-file SHA-256, table counts, attachments), staged restore with
validation and explicit confirmation, backup history. CSV student import with row-level error report.

## Milestone 7 — Security and permissions (Done)
PBKDF2-HMAC-SHA256 (120k iterations, per-user salt/iterations), permission checks in repositories,
role editor with the full permission catalogue, audit log, parameterised SQL, no plain-text secrets.

## Milestone 8 — Platform refinement (Partial)
Adaptive layouts: sidebar ≥1080, dense desktop grids, bottom navigation and touch-sized controls on
mobile, keyboard-friendly forms. **Not verified on real Windows/Android hardware** — see
`docs/BUILD_GUIDE.md` for the toolchain requirement and `docs/IMPLEMENTATION_REPORT.md` for the honest
status of builds.

## Milestone 9 — Testing (Done, scope documented)
59 automated tests pass: unit (formatting, money, grading/results, validation, hashing, permissions),
database/integration (schema, constraints, attendance duplicates, marks/results, invoice idempotency,
payment idempotency/overpayment/reversal, backup archive), widget (shared components). See
`docs/TESTING_STRATEGY.md`.

## Milestone 10 — Documentation and handoff (Done)
`PROJECT_AUDIT`, `ARCHITECTURE`, `IMPLEMENTATION_PLAN`, `DATABASE_DESIGN`, `TESTING_STRATEGY`,
`BUILD_GUIDE`, `IMPLEMENTATION_REPORT`, portable `scripts/*.ps1`.

## Known gaps
1. Official logo asset files were never supplied (documented, override supported).
2. Windows and Android release builds were not produced here: the machine has no Visual Studio C++
   toolchain and no Android SDK/JDK. Commands are provided and unverified.
3. Inventory/library, transport, hostel and cloud sync are out of scope by design (offline-first school
   management only).
