# EDORA — Main PC Build, Verification & Release Report

**Date:** 2026-11-21
**Project Root:** `D:\Projects\EDORA`
**App Name / Version:** `edora` `1.0.0+1` (`bd.edora.edora`)

---

## Phase 1 — Initial Project Inspection

### Completeness & Structure

The transferred project at `D:\Projects\EDORA` is a complete Flutter project with both Windows and Android platform folders, tests, scripts, fonts, and documentation:

| Path | Contents / Count | Status |
|---|---|---|
| `lib/` | 95 Dart files (`app/`, `core/`, `shared/`, `features/`) | Present & complete |
| `test/` | 6 test files (`unit/`, `database/`, `widget/`) | Present |
| `integration_test/` | Not present in transferred source | Absent |
| `android/` | Kotlin/Gradle DSL (`AGP 9.3.1`, `Kotlin 2.4.20`, `Gradle 9.5.0`, `applicationId = bd.edora.edora`) | Present |
| `windows/` | CMake Windows runner (`BINARY_NAME = edora`, `Runner.rc`, `app_icon.ico`) | Present |
| `assets/fonts/` | `Inter[opsz,wght].ttf`, `Niramit-{Regular,Medium,SemiBold}.ttf`, `HindSiliguri-{Regular,Medium,SemiBold,Bold}.ttf`, `NotoSansBengali[wdth,wght].ttf` | All declared fonts present |
| `assets/brand/` | `README.md` (vector mark rendered in `lib/shared/widgets/edora_logo.dart`; optional external logo files override via `assets/brand/` or Settings) | Present |
| `scripts/` | 8 PowerShell helper scripts (`_common.ps1`, `verify_environment.ps1`, `pub_get.ps1`, `init_platforms.ps1`, `run_tests.ps1`, `build_windows.ps1`, `build_android.ps1`, `build_all.ps1`) | Present |
| `docs/` | 7 existing documentation files (`ARCHITECTURE.md`, `BUILD_GUIDE.md`, `DATABASE_DESIGN.md`, `IMPLEMENTATION_PLAN.md`, `IMPLEMENTATION_REPORT.md`, `PROJECT_AUDIT.md`, `TESTING_STRATEGY.md`) | Present |
| `pubspec.yaml` / `pubspec.lock` | Both present (103 locked packages) | Present |
| `.gitignore` / `analysis_options.yaml` / `README.md` | Present | Present |

### Initial Issues Found During Transfer Inspection

1. **Git not initialized:** `.git/` was not present at initial inspection (Git will be initialized cleanly in Phase 9 without deleting files).
2. **Stale coding-machine artifacts transferred in folder:**
   - `android/local.properties` pointed to the coding machine path: `flutter.sdk=D:\\EDORA\\.tooling\\flutter-sdk` (must be regenerated for this PC during Phase 4).
   - `.tooling/` (contains coding-machine `flutter-sdk` and `pub-cache`), `.dart_tool/`, `build/`, `.idea/`, `.freebuff/`, `.cloud-attachments/`, `.flutter-plugins-dependencies`, `edora.iml`, and `windows/flutter/ephemeral/` were present from the previous machine and must be excluded from future portable transfers.
3. **No hardcoded coding-machine paths in source code:** A scan across `lib/`, `test/`, `scripts/`, `android/`, and `windows/` found zero coding-machine absolute paths in Dart or platform source files (only `android/local.properties`, which is a generated local file, and the optional fallback lookup `.tooling\flutter-sdk` in `scripts/_common.ps1`).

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
| Android Platforms | `android-34`, `android-35`, `android-36` | OK |
| Android Build Tools | `34.0.0`, `35.0.0`, `36.0.0`, `36.1.0` | OK |
| Android Command-Line Tools | `D:\Android\sdk\cmdline-tools\latest` | OK |
| Android Platform Tools (ADB) | `1.0.41` (`37.0.1-15733141`) at `D:\Android\sdk\platform-tools\adb.exe` | OK |
| Android NDK | `27.0.12077973`, `28.2.13676358` | OK |
| Android Licenses | All licenses accepted | OK |
| Java JDK | Eclipse Adoptium OpenJDK `17.0.21+9` (`C:\Program Files\Eclipse Adoptium\jdk-17.0.21.9-hotspot`) | OK |
| Git | `2.56.1.windows.1` | OK |

---

## Phase 3 — Android Device Pairing (Status)

- Target device from attachment: **V2446** (`192.168.10.150`, debugging port `41421`, pairing port `36607`; pairing code intentionally omitted).
- Initial check at `10:57`:
  - ICMP ping to `192.168.10.150` succeeded.
  - TCP connect to debugging port `192.168.10.150:41421` succeeded (wireless debugging is active on the target device).
  - TCP connect to pairing port `192.168.10.150:36607` failed (`TcpTestSucceeded: False`), and `adb pair` returned a protocol fault / `adb connect` failed because the temporary pairing dialog from the `10:48` screenshot had closed/expired before pairing ran.
  - An unrelated wireless device (`M2101K6I`) was visible on the LAN and was strictly NOT used.
- **Next step:** Request a fresh wireless debugging pairing code and port for `V2446` (keeping the pairing dialog open) before starting Phase 7.

---

---

## Phase 4 — Dependencies & Project Preparation

- Removed stale coding-machine `android/local.properties` (`flutter.sdk=D:\\EDORA\\.tooling\\flutter-sdk`).
- Executed `flutter clean` followed by `flutter pub get`.
- `pubspec.lock` remained **byte-for-byte identical** before and after (`SHA-256: 5D0A7E7B2580349127503BF0A3FB8BFEB8FBD88514ECE3394F05277CE579D671`); zero packages were casually upgraded.
- `android/local.properties` was regenerated cleanly for this Main PC (`flutter.sdk=D:\\src\\flutter`).
- Verified all declared fonts and asset directories in `pubspec.yaml` exist on disk.

---

## Phase 5 — Static Analysis & Automated Testing

| Check | Command | Result |
|---|---|---|
| Static analysis | `flutter analyze` | **0 errors, 0 warnings**, 103 info-level lints (majority are Flutter 3.50 deprecation notices for `package:flutter/material.dart` -> `material_ui`, plus `prefer_const_constructors`, deprecated `Radio` `groupValue`/`onChanged`, and 2 `use_build_context_synchronously` infos in `students_screen.dart` and `timetable_screen.dart`). Exit code `1` due to info-level hints. |
| Unit, DB & Widget tests | `flutter test --reporter expanded` | **59 total: 59 passed, 0 failed, 0 skipped.** |
| Integration tests (`integration_test/`) | N/A | No `integration_test/` directory in project; SQLite repository end-to-end workflows are covered in `test/database/workflow_test.dart`. |

---

## Phase 6 — Windows Release Build & Verification

- Command: `flutter build windows --release` -> **Succeeded** (134.9s).
- **Executable name:** `edora.exe`
- **Full EXE path:** `D:\Projects\EDORA\build\windows\x64\runner\Release\edora.exe`
- **Full Release folder:** `D:\Projects\EDORA\build\windows\x64\runner\Release\`
- **Distribution contents (must be distributed together):**
  - `edora.exe`, `flutter_windows.dll`, `sqlite3.dll`, `sqlite3_flutter_libs_plugin.dll`, `pdfium.dll`, `printing_plugin.dll`, `file_selector_windows_plugin.dll`, `dartjni.dll`
  - `data\app.so`, `data\icudtl.dat`, `data\flutter_assets\`
- **Runtime verification executed:**
  - Launched freshly compiled `edora.exe` -> Process ran stably (`WorkingSet ~128 MB`, valid `MainWindowHandle`), no crash.
  - Confirmed SQLite database initialization at `%APPDATA%\bd.edora\edora\edora.db` (WAL mode active; `edora.db-wal` populated to ~470 KB with 38 tables + seed data, `attachments\` directory created).
  - Closed cleanly and reopened -> Process restarted cleanly and persisted existing database files.
- **Note on interactive Windows UI walkthrough:** Startup, window creation, database initialization, and close/reopen persistence were verified automatically on the compiled release executable; interactive end-to-end UI clicking (setup wizard, themes, PDF preview, backup/restore UI) should be confirmed interactively alongside Android device testing.

---

## Phase 7 & 8 — Android Release APK & Real-Device Testing (Awaiting Fresh Pairing Code)

- Blocked strictly at Phase 3 until target device **V2446** (`192.168.10.150`) is paired with a fresh wireless debugging pairing code and port.
- Per project rules, Android release build (`flutter build apk --release`) and real-device installation/testing have NOT been started and the unrelated wireless device (`M2101K6I`) was NOT used.

---

## Phase 9 & 10 — Portable Machine-to-Machine Transfer System

- Initialized Git repository on `main` (`b212a3c`, `89c182e`, `93be2df`) without deleting any project files.
- Updated `.gitignore` to exclude `.freebuff/`, SQLite WAL/SHM files, signing keys (`*.keystore`, `*.p12`, `*.pem`, `*.key`), `.env.*`, `EDORA-Transfer/`, and `.edora-import-backups/`.
- Created and verified:
  - `scripts/Export-For-Coding-Machine.ps1`
  - `scripts/Import-From-Coding-Machine.ps1`
  - `docs/MACHINE_TRANSFER_WORKFLOW.md`
- Verified round-trip export -> import check: **177 source files** packaged cleanly into `EDORA-Transfer\EDORA-Source-v1.0.0-1-20261121-050932.zip` (1,783,234 bytes), SHA-256 verified, zero forbidden/local files included, pre-import safety backup created automatically.

