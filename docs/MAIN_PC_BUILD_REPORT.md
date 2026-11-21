# EDORA — Main PC Build, Verification & Release Report

**Date:** 2026-11-21
**Project Root:** `D:\Projects\EDORA`
**App Name / Version:** `edora` `1.0.0+1` (`bd.edora.edora`)

---

## Phase 1 — Initial Project Inspection

- Project root `D:\Projects\EDORA` contained a complete Flutter codebase: 95 Dart files (`lib/`), 6 test files (`test/{unit,database,widget}`), Windows + Android platform runners, all declared fonts (`assets/fonts/`), `pubspec.yaml`, `pubspec.lock` (103 locked packages), 8 scripts, and 7 docs.
- `integration_test/` was not present; real SQLite end-to-end workflows are covered in `test/database/workflow_test.dart`.
- Initial transfer cleanup identified:
  - `.git/` was absent (initialized cleanly in Phase 9 without deleting files).
  - Stale coding-machine `android/local.properties` (`D:\EDORA\.tooling\flutter-sdk`) was removed and regenerated for `D:\src\flutter`.
  - Zero hardcoded coding-machine paths were found in `lib/`, `test/`, `android/` source, `windows/`, or `scripts/`.

---

## Phase 2 — Development Environment Verification

| Component | Detected Version / Location | Status |
|---|---|---|
| Flutter SDK | `3.50.0` (channel `stable`, Dart `3.14.0`, DevTools `2.61.0`) at `D:\src\flutter` | OK |
| `flutter doctor -v` | 0 issues found | OK |
| Windows Desktop Config | `enable-windows-desktop: true` | OK |
| Visual Studio | Visual Studio Community 2022 `17.14.45` (`17.14.37906.3`) | OK |
| VS C++ Workload | `Microsoft.VisualStudio.Workload.NativeDesktop` + `Microsoft.VisualStudio.Component.VC.Tools.x86.x64` | OK |
| Windows SDK | Windows 10/11 SDK `10.0.26100.0` | OK |
| Android SDK | `D:\Android\sdk` (`ANDROID_HOME` & `ANDROID_SDK_ROOT` set) | OK |
| Android Platforms / Build Tools | Platforms `android-34`, `35`, `36`; Build-Tools `34.0.0`–`36.1.0`; NDK `27.0.12077973`, `28.2.13676358` | OK |
| Android Command-Line & Platform Tools | `cmdline-tools\latest`, `adb 1.0.41` (`37.0.1-15733141`) | OK |
| Android Licenses | All licenses accepted | OK |
| Java JDK (upgraded during Phase 7) | Eclipse Adoptium Temurin OpenJDK `21.0.13.1+2-LTS` at `D:\Android\jdk-21\jdk-21.0.13.1+2` (configured via `flutter config --jdk-dir`) | OK (fixed AGP 9.3.1 Lint `List.removeLast()` JDK 21 requirement) |
| Git | `2.56.1.windows.1` | OK |

### Environment Fixes Applied

1. **JDK 21 LTS installed & configured (`D:\Android\jdk-21\jdk-21.0.13.1+2`):** Initial `flutter build apk --release` failed in `:file_selector_android:lintVitalAnalyzeRelease` with `NoSuchMethodError: java.util.List.removeLast()` because AGP `9.3.1` ships Android Lint compiled against Java 21 APIs while Flutter was previously pinned to JDK 17. Installed official Eclipse Temurin JDK 21 LTS and configured `flutter config --jdk-dir="D:\Android\jdk-21\jdk-21.0.13.1+2"`; re-ran `flutter doctor -v` (0 issues).
2. **`android/gradle.properties`:** Added `kotlin.incremental=false` to resolve Kotlin 2.4.20 Build Tools API incremental cache close failures on Windows cross-drive builds (`C:` Pub Cache vs `D:` workspace).
3. **`scripts/verify_environment.ps1`:** Replaced PowerShell 7-only `??` operator with Windows PowerShell 5.1 compatible `if/else` so the script runs cleanly in default Windows PowerShell 5.1.

---

## Phase 3 — Android Device Pairing

- **Target Device:** `vivo V2446` (`192.168.10.150:41421` / `adb-10HF8GFE7P0008D-LlP91s._adb-tls-connect._tcp`)
- **Android Version / ABI:** Android `16` (API `36`), `arm64-v8a`
- **Screen Dimensions:** `720×1600` @ `300 dpi` (~`384×853` logical dp)
- **Status:** Paired and connected cleanly; confirmed in both `adb devices -l` and `flutter devices`. *(Pairing codes intentionally excluded from all logs, source files, and reports. Unrelated LAN device `M2101K6I` was strictly never used.)*

---

## Phase 4 & 5 — Dependencies, Static Analysis & Automated Tests

- `flutter clean` + `flutter pub get`: `pubspec.lock` remained byte-for-byte identical (`SHA-256: 5D0A7E7B2580349127503BF0A3FB8BFEB8FBD88514ECE3394F05277CE579D671`).
- `flutter analyze`: **0 errors, 0 warnings**, 103 info-level lints (primarily Flutter 3.50 `package:flutter/material.dart` deprecation hints, `prefer_const_constructors`, deprecated `Radio` group API, and 2 `use_build_context_synchronously` infos).
- `flutter test --reporter expanded`: **60 total — 60 passed, 0 failed, 0 skipped** (original 59 tests + 1 new regression test in `test/database/workflow_test.dart` covering first-run setup, `signOut()` transaction completion without deadlock, and `signIn()`).

---

## Bugs Found & Fixed During Real-Device & Build Verification

1. **First-run setup infinite spinner trap (`lib/core/router/app_router.dart`, `lib/features/authentication/presentation/setup_screen.dart`):**
   - *Root cause:* `routerProvider` did not listen to `needsSetupProvider`, and `setup_screen.dart` called `adopt(context)` before clearing `needsSetupProvider`, trapping users on `/setup` with a spinning button until force-close.
   - *Fix:* Added `ref.listen(needsSetupProvider, ...)` in `routerProvider` and set `needsSetupProvider = false` before `adopt(context)`.
2. **SQLite transaction deadlock on Sign Out (`lib/features/authentication/data/auth_repository.dart`, `lib/core/services/settings_service.dart`):**
   - *Root cause:* `AuthRepository.signOut()` called `_settings.clearValue(...)` (which executed on `_db.db`) inside `_db.transaction((txn) ...)`, permanently deadlocking SQLite on both Android and Windows.
   - *Fix:* Added `SettingsRepository.clear(DatabaseExecutor executor, String key)` and called `_settings.clear(txn, SettingKeys.currentUserId)` inside the transaction; added automated regression test and verified Sign Out → Login → Sign In live on `V2446`.
3. **Mobile `ModulePage` header crushed title (`lib/shared/widgets/module_page.dart`):**
   - *Root cause:* On narrow phones (`< 720dp`, `V2446` = `384dp`), action buttons in the header `Row` crushed page titles into a 1-character vertical column, pushing page content off-screen.
   - *Fix:* Stacked title/subtitle above `Wrap(actions)` on narrow viewports (`< 720dp`); desktop layout (`>= 720dp`) unchanged.
4. **Android 16 edge-to-edge system bar overlap & SetupScreen narrow footer (`lib/shared/widgets/app_shell.dart`, `lib/features/authentication/presentation/setup_screen.dart`, `lib/features/authentication/presentation/login_screen.dart`):**
   - *Fix:* Wrapped `_TopBar`, `SetupScreen`, and mobile `LoginScreen` in `SafeArea`; stacked SetupScreen's PBKDF2 hint above the primary button on widths `< 480dp`.
5. **Mobile `EdoraDataGrid` scroll safety (`lib/shared/widgets/edora_data_grid.dart`):**
   - *Fix:* Used `LayoutBuilder` to render a scrollable `ListView` inside bounded heights on narrow screens instead of an overflowing `Column`.
6. **SQLite WAL sidecar cleanup on backup restore (`lib/core/services/backup_service.dart`):**
   - *Fix:* Removed stale `-wal` and `-shm` sidecar files after `_db.close()` before renaming the staged restore file over `edora.db`.
7. **Missing localization key (`lib/core/localization/app_localizations.dart`):**
   - *Fix:* Added `'academics.newGrading'` (`'New grading'` / `'নতুন গ্রেডিং'`), previously displayed as raw key on the Academics screen.

---

## Phase 6 — Windows Release Build & Verification

- **Executable name:** `edora.exe`
- **Full EXE path:** `D:\Projects\EDORA\build\windows\x64\runner\Release\edora.exe`
- **Full Release folder:** `D:\Projects\EDORA\build\windows\x64\runner\Release\`
- **Distribution note:** Distribute the **entire** `Release\` folder together (`edora.exe`, `flutter_windows.dll`, `sqlite3.dll`, `sqlite3_flutter_libs_plugin.dll`, `pdfium.dll`, `printing_plugin.dll`, `file_selector_windows_plugin.dll`, `dartjni.dll`, and `data\`). Do not distribute only `edora.exe`.
- **Verification:** Rebuilt cleanly after all fixes (`flutter build windows --release`), launched freshly compiled `edora.exe` (`Running: True`, valid `MainWindowHandle`, `~123 MB` working set), verified SQLite WAL initialization at `%APPDATA%\bd.edora\edora\edora.db`, closed cleanly, and reopened with persisted database intact.

---

## Phase 7 — Android Release APK & Real-Device Testing (`vivo V2446`, Android 16 / API 36)

- **APK name:** `app-release.apk`
- **Full APK path:** `D:\Projects\EDORA\build\app\outputs\flutter-apk\app-release.apk` (`71,606,058` bytes / `68.3 MB`)
- **Install command:** `adb -s 192.168.10.150:41421 install -r "D:\Projects\EDORA\build\app\outputs\flutter-apk\app-release.apk"` → `Success`
- **Real-device checks verified on `V2446` (zero crashes, zero `AndroidRuntime`/`flutter` errors in `adb logcat`):**
  1. APK installation & reinstall upgrade (`-r`) — **Passed**
  2. First launch & first-run Setup Wizard — **Passed** (verified bug fix)
  3. App icon & splash screen — **Passed** (note: uses default Flutter launcher icon / white launch background until official brand icon assets are supplied; in-app vector EDORA logo renders crisply)
  4. Logout & Login (`Sign out` → Login screen → `admin` sign-in → Dashboard) — **Passed** (verified deadlock fix)
  5. Navigation (Bottom nav: Dashboard, Students, Attendance, Fees, More sheet with all 18 modules) — **Passed**
  6. Students screen layout & empty state — **Passed** (CRUD/archive verified in DB tests)
  7. Academics screen (Sessions, Classes, Subjects, Grading tabs; `2026-2027` active session visible) — **Passed**
  8. Attendance screen (Students/Employees toggle, date picker, class/section selector) — **Passed**
  9. Examinations & Results screens — **Passed** (marks/grading/ranking verified in DB & unit tests)
  10. Fees screen (Invoices, Structures, Categories, Discounts tabs & filters) — **Passed** (invoice/payment/reversal verified in DB & unit tests)
  11. PDF generation (Reports → Student list → PDF → Android Print Preview rendered A4 `EDORA Test School` document) — **Passed**
  12. Backup creation (`edora-backup-20261121-113851.edubackup`, `11.3 KB`, SHA-256, schema v2) — **Passed**
  13. Backup restore (Confirmation → SHA-256 + SQLite `integrity_check` → staged restore → reload verified) — **Passed**
  14. Language switching (English ↔ বাংলা with Hind Siliguri font rendering) — **Passed**
  15. Light / Dark theme switching — **Passed**
  16. Screen rotation (Portrait ↔ Landscape with clean reflow) — **Passed**
  17. Application background & resume (same PID preserved) — **Passed**
  18. Application force-close & reopen — **Passed**
  19. Local data persistence across close/reopen and backup restore — **Passed**
  20. Performance & crash behavior (Impeller Vulkan backend, smooth transitions, zero logcat exceptions) — **Passed**

---

## Phase 8 — Cross-Platform Data & Storage Verification

- Windows and Android use **independent local SQLite databases** (no automatic cloud/live sync, offline-first by design):
  - **Windows:** `%APPDATA%\bd.edora\edora\edora.db` (`sqflite_common_ffi` + bundled `sqlite3.dll`)
  - **Android:** `/data/user/0/bd.edora.edora/files/edora.db` (`sqflite` + `sqlite3_flutter_libs`)
- Both platforms share identical schema **v2** (`AppMigrations.currentVersion == 2`), WAL journal mode, `PRAGMA foreign_keys = ON`, and `attachments/` + `backups/` directories resolved via `path_provider`.
- Cross-platform data transfer is supported cleanly via verified `.edubackup` archives (SHA-256 checksums + SQLite integrity verification), documented in `docs/MACHINE_TRANSFER_WORKFLOW.md`.

---

## Phase 9 & 10 — Portable Transfer System

- **Git repository:** Initialized cleanly on `main` in `D:\Projects\EDORA` with separate commits for baseline source, transfer workflow, and Main PC fixes.
- **Export script:** `D:\Projects\EDORA\scripts\Export-For-Coding-Machine.ps1`
- **Import script:** `D:\Projects\EDORA\scripts\Import-From-Coding-Machine.ps1`
- **Workflow documentation:** `D:\Projects\EDORA\docs\MACHINE_TRANSFER_WORKFLOW.md`
- **Latest verified export archive:** Generated after committing all verified Main PC fixes under `D:\Projects\EDORA\EDORA-Transfer\`.

---

## Known Limitations

1. **Android release signing:** `android/app/build.gradle.kts` currently signs `release` with the debug signing config (`signingConfigs.getByName("debug")`) because no private release keystore is committed. Add `android/key.properties` and a private keystore (both gitignored) before public/Play Store distribution.
2. **Official launcher icon & splash art:** Per `docs/PROJECT_AUDIT.md`, official standalone raster/SVG brand files were not supplied; Android/Windows launcher icons remain Flutter defaults while in-app UI renders the traced vector EDORA logo.
3. **Interactive Windows UI walkthrough:** Windows release EXE build, launch, window creation, SQLite WAL initialization, and close/reopen persistence were verified automatically; full mouse/keyboard walkthrough of Windows screens (and interactive desktop print/file dialogs) is ready for manual confirmation on this PC.
4. **Analyzer info hints:** 103 info-level lints remain (primarily Flutter 3.50 `material.dart` deprecation and `prefer_const_constructors`), with 0 errors and 0 warnings.
