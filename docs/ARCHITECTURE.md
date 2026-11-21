# EDORA — Architecture

## 1. Shape of the system

Single Flutter application (one package, no micro-packages) built around a
feature-first tree with a thin shared core. The same Dart business logic, schema
and repositories serve Windows and Android; only the shell (navigation chrome)
is adaptive.

```
UI (features/*/presentation)  ── Riverpod providers/controllers
        │
        ▼
Repositories (features/*/data)  ── SQL only, parameterised, transactional
        │
        ▼
core/database (schema, migrations, connection) ── SQLite
```

No repository talks to another repository's tables directly; cross-module
operations (admission → student, payment → invoice status, promotion →
enrollment) are performed inside a single `db.transaction` in the owning
repository.

## 2. Directory map

```
lib/
  main.dart                 entry point: bootstrap + ProviderScope
  app/
    bootstrap.dart          DB path resolution, migration, session restore
    app.dart                MaterialApp.router, themes, locales
  core/
    constants/              app info, enum codes, table names
    database/               schema DDL, migration steps, connection, seed data
    localization/           AppLocalizations (en/bn), delegate, context.l10n
    router/                 GoRouter graph + auth redirect
    security/               PBKDF2 hasher, permission catalogue, AuthContext
    services/               settings, session, audit, sequence, exports,
                            pdf (report cards, receipts, invoices, payslips),
                            backup/restore
    theme/                  colours/tokens, typography, light & dark themes
    utils/                  formatters (numerals, currency, dates), validators,
                            exceptions, ids/checksums
  shared/
    models/                 immutable domain models grouped by domain
    state/                  AsyncListController<T> (search/sort/filter/refresh)
    widgets/                logo, adaptive shell, data grid, form dialog,
                            cards, badges, empty/loading/error states, charts
  features/
    <module>/
      data/                 repository (SQL)
      presentation/          screens, dialogs, providers
```

`docs/IMPLEMENTATION_PLAN.md` tracks which module is at which state.

## 3. State management

- **Riverpod 2** (`flutter_riverpod`), no code generation, no `build_runner`
  (keeps the source portable and buildable without extra steps).
- `databaseProvider` (overridden at bootstrap with the opened `AppDatabase`),
  `authProvider` (current `AuthContext`), `settingsProvider` (theme, locale,
  currency, school identity), `sessionProvider` (current academic session).
- List screens share `AsyncListController<T>`: it owns
  `AsyncValue<List<T>>` plus `search`, `sortBy`, `ascending` and a filter map,
  and exposes `load / refresh / setSearch / setSort / setFilter`. A module adds
  its own query method to the repository and a subclass of ~20 lines.
- Dashboard uses a single `FutureProvider` aggregating one query plan
  (`DashboardRepository.load()`) that returns real aggregates from SQL
  (`COUNT`, `SUM`, `GROUP BY`), never constants.

## 4. Navigation

`go_router` with one `ShellRoute` (adaptive `AppShell`) and a route per module.
Redirect rules: unauthenticated → `/login`; authenticated on `/login` → `/dashboard`;
a route guarded by a permission the role lacks → `/forbidden`.
Desktop uses the navy sidebar; mobile uses a 5-item bottom bar plus a "More"
sheet listing every module the role may open. Back navigation uses the platform
route stack (`Navigator.pop` semantics, Android back handled by `go_router`).

## 5. UI system

- `EdoraTokens` (`ThemeExtension`) carries semantic colours (surfaces, borders,
  muted text, sidebar, table header, chart grid) so widgets never branch on
  `Brightness`.
- Brand palette is fixed by the approved Step 1 board; spacing uses a 4/8/12/16/24
  scale; radius 8 for inputs, 12 for cards, 16 for sheets.
- `EdoraLogo` paints the approved mark as vector with three variants
  (two-tone, reversed, monochrome) and prefers official assets when configured.
- Reusable widgets: `EdoraCard`, `MetricCard`, `EdoraDataGrid`, `EdoraFormDialog`
  (declarative field specs + validation), `EdoraSearchBar`, `StatusBadge`,
  `EmptyState`, `ErrorState`, `LoadingState`, `ConfirmDialog`, `EdoraButton`,
  `SectionHeader`, `MiniBarChart`, `MiniLineChart`.
- `EdoraFormDialog` is the single place that builds forms: each module supplies
  a list of `FormFieldSpec` (type: text/number/date/dropdown/textarea/switch/
  multiselect) and a submit callback. Validation, bilingual labels, keyboard
  types, focus traversal and error display are implemented once.

## 6. Data layer

- One SQLite database file `edora.db` (`path_provider` application support dir),
  WAL mode, `PRAGMA foreign_keys = ON` on every connection.
- `AppMigrations`: ordered steps (`v1` base schema → `v2` notices/backups/
  settings/counters/audit), guarded by `PRAGMA user_version`, executed in a
  transaction.
- Every write that touches more than one row runs inside `db.transaction`.
- Derived values (`fee_invoices.paid_amount`, `status`) are recomputed from
  `fee_payments` inside the same transaction that inserts a payment, so a
  cancelled/reversed payment cannot leave a stale balance.
- Sequences (`ADM-…`, `EDU-…`, `INV-…`, `RCP-…`, `APP-…`) come from the
  `counters` table via `UPDATE … RETURNING`-style read-modify-write inside the
  transaction that consumes them.

## 7. Security

- PBKDF2-HMAC-SHA256, 120 000 iterations, 16-byte random salt, stored as
  `password_hash` + `password_salt` + `hash_iterations`; comparison is
  constant-time over the derived bytes.
- `AuthContext.require(Permission)` is called by every mutating repository
  method, so hiding a button is never the only control. `PermissionDenied`
  propagates to the UI as a friendly message and is written to `audit_logs`.
- Audit log rows for login, logout, user/role changes, deletions, payments,
  restores and settings changes.
- Local-only limitation documented in `docs/BUILD_GUIDE.md`: the SQLite file is
  protected by OS file permissions, not by encryption at rest.

## 8. Documents and exports

- `pdf` + `printing`: A4 report cards, invoices, receipts, payslips, timetable,
  tabular reports. Fonts embedded from `assets/fonts` (Inter, Niramit,
  Hind Siliguri) so Bangla text prints without a system font.
- CSV via `csv`, plus SpreadsheetML (`.xls`) generated from the same row model so
  Excel opens exported reports without an extra dependency.
- Imports parse CSV with a header row; unknown columns are ignored and errors are
  reported per row instead of aborting the batch.

## 9. Backup

`.edubackup` = ZIP (stored, no compression for the DB file so checksums stay
byte-exact) containing `manifest.json`, `database/edora.db` and
`attachments/**`. Manifest lists app version, schema version, created_at, row
counts, and a SHA-256 per entry. Restore validates manifest signature fields,
checksums, schema compatibility and runs `PRAGMA integrity_check` on a temporary
copy before replacing the live database; a rollback copy is kept if the swap
fails.

## 10. Deliberate non-goals

Cloud sync, multi-tenant hosting, biometrics, chat, payroll tax engines and
e-commerce are out of scope by requirement. Features that would need a server
(remote parent portal) are documented as future work rather than stubbed.
