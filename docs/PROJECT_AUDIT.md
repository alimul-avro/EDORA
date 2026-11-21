# EDORA — Milestone 0 Project Audit

Date: 2026-11-21 · Auditor: implementation engineer · Scope: `D:\EDORA`

## 1. What was found in the workspace

```
D:\EDORA
├── .cloud-attachments/   (2 composite design boards, webp)
├── .freebuff/            (agent metadata)
└── (nothing else)
```

**There is no existing Flutter foundation.** No `pubspec.yaml`, no `lib/`, no
database, no scripts, no tests, no documentation, no platform folders. The audit
outcome is therefore: *greenfield build against the approved designs*, not a
refactor of prior work.

| Audited item | Result |
| --- | --- |
| Existing architecture / reusable widgets | None |
| Existing themes / localization | None |
| Existing SQLite schema / migrations | None |
| Existing scripts / build tooling | None |
| Existing tests | None |
| Existing documentation | None |
| Approved Step 1 brand identity | Supplied as one composite board (image 1) |
| Approved Step 2 UI/UX design | Supplied as one composite board (image 2) |
| Individual logo files (SVG/PNG/app icon) | **Not supplied** — see §4 |

Nothing was deleted or replaced: there was no working code to preserve.

## 2. Approved design extraction (authoritative reference)

### 2.1 Brand (Step 1)

- Mark: open book whose pages fold into an upward arrow/leaf; two-tone.
- Lockup: symbol + `EDORA` wordmark (bold, tracked) + `School Management System`.
- Palette: Primary `#0F2858`, Secondary `#14B8A6`, Accent `#10B981`,
  Light background `#F8FAFC`, Dark background `#1E293B`, Primary text `#334155`,
  Success `#16A34A`, Warning `#CABA04`, Error `#DC2626`, Information `#0284C7`.
- Typography: **Inter** (Bold headings, Regular body), **Niramit** (localised text).
- Usage rules: two-tone mark on light; reversed mark on dark (white + teal);
  never rotate, recolour, low-contrast or place on a busy background; monochrome
  variants for stamps/print; app icon = rounded navy tile with mark.

### 2.2 Product UI (Step 2)

- Desktop shell: navy sidebar with icon+label menu (Dashboard, Students,
  Admissions, Fees, Attendance, Exams), EDORA lockup at the top, school block,
  light/dark toggle at the bottom; top bar with academic-session selector,
  global search, notification bell, avatar; content area with KPI cards
  (Total Students / Present Today / Collections), "Major Metric" selector,
  session selector, "Generate Report" primary button.
- Mobile shell: app bar with logo, KPI tiles (2-up), search, "Quick actions"
  grid (Students, Present, Collection, Notices), "Export / Reports" card,
  bottom navigation (5 items), card lists with avatars and status pills.
- Attendance marking: dark-mode list with per-student Present/Absent switch and
  a sticky action bar ("Mark 0/8 Present" + Save).
- Components: primary/secondary/danger buttons (bilingual labels), input fields,
  dropdowns, badges (`Active`, `Paid`), date picker, sidebar variants
  (Slidebar / Hover / Active), data grids with search + Export buttons.
- Artefacts: A4 report card, A4 invoice, A4 receipt with school header, table,
  totals, signature blocks and barcode-style numbering.

## 3. Gaps identified and decision taken

| Gap | Decision |
| --- | --- |
| No Flutter project scaffolding | Created `pubspec.yaml`, `analysis_options.yaml`, full `lib/` tree, `test/`, `scripts/`, `docs/` |
| No logo files (only a composite board) | Vector reproduction of the approved mark (`EdoraMarkPainter`) with light/dark/mono variants; official files can be dropped into `assets/brand/` and wired via Settings with **no code change** (see `assets/brand/README.md`) |
| No school/tenant data | First-run setup seeds roles, admin account (forced password change), grading systems, fee/expense categories, demo-free empty state |
| No Flutter SDK on the audit machine | SDK installed to `.tooling/` (git-ignored, not part of the shippable source) strictly to run `flutter analyze` / `flutter test`; Windows/Android **build** toolchains were not present — documented as unverified |
| Desktop and Android SQLite differ | `sqflite` on Android, `sqflite_common_ffi` on Windows, one shared schema and one repository layer |
| PDF + Bangla | Inter/Niramit/Hind Siliguri embedded as PDF fonts; complex-script conjunct shaping limits documented in `docs/TESTING_STRATEGY.md` |

## 4. Missing design asset — reported, not invented

The Step 1 board lists deliverables *"SVG Vector Files, Transparent PNGs (HD),
App Icons (Windows/Android), Brand Guidelines PDF"*. **Those files were not
provided.** A raster board cannot be scaled to an app icon or a 4× wordmark
without fabricating pixels. Handling:

1. The approved geometry and colours are reproduced as a resolution-independent
   vector (`lib/shared/widgets/edora_logo.dart`), so no raster is up-scaled.
2. Settings accepts official asset paths for the horizontal logo and symbol
   (`BrandAssetKeys`), and the widget prefers those files when present.
3. The monochrome and dark variants follow the board's usage rules exactly.
4. The gap is repeated in the final implementation report so the client can
   drop in the official files.

## 5. Constraints carried into implementation

- Offline-first, local-only, no cloud dependency, no telemetry.
- Windows + Android from one codebase; adaptive layouts, not stretched mobile.
- All money as `REAL` with `roundTo(2)` at write time plus transaction-level
  integrity rules; no floating drift in stored totals (paid amounts are derived
  from payments, never typed by hand).
- Deleting a student archives the record; financial and academic history is
  never cascaded away.
- Never hardcode absolute machine paths; all output paths derive from
  `path_provider` and the user's chosen export directory.
