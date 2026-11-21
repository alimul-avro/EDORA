# EDORA — Build Guide

## 1. Requirements

| Tool | Version | Needed for |
|---|---|---|
| Flutter SDK (stable) | 3.22+ (developed against 3.50.1 / Dart 3.14) | all targets |
| Visual Studio 2022 | "Desktop development with C++" workload | Windows release build |
| Android Studio / SDK + JDK 17 | compileSdk from `android/app/build.gradle` | Android release build |
| Windows 10/11 | x64 | desktop runtime |

No cloud account, server or API key is required. EDORA is offline-first.

## 2. First run on a new PC

```powershell
# from the project root
flutter --version                 # confirm the SDK is on PATH
powershell -ExecutionPolicy Bypass -File .\scripts\verify_environment.ps1
powershell -ExecutionPolicy Bypass -File .\scripts\pub_get.ps1
powershell -ExecutionPolicy Bypass -File .\scripts\init_platforms.ps1   # only if windows/ or android/ is missing
flutter run -d windows            # or: flutter run -d <android-device-id>
```

`init_platforms.ps1` runs `flutter create --platforms=windows,android .`; it adds platform folders and
leaves `lib/`, `pubspec.yaml`, `assets/` and `docs/` untouched.

The scripts resolve the SDK from `PATH` first, then from `.tooling\flutter-sdk\bin\flutter.bat`. No
machine-specific absolute path is hard-coded in the project or its scripts.

## 3. Verification

```powershell
flutter pub get
flutter analyze --no-pub
flutter test
```

Expected: analyzer reports no errors, and the test suite passes (59 tests at handoff).

## 4. Windows release

```powershell
flutter build windows --release
```

Output: `build\windows\x64\runner\Release\edora.exe` (Flutter may place it under
`build\windows\runner\Release\` depending on SDK version). Ship the whole `Release` folder —
`flutter_windows.dll`, `data\`, and plugin DLLs live beside the executable.

If the build stops with *"Visual Studio not found"* or a missing `cl.exe`, install the C++ workload;
`flutter doctor -v` names the missing component.

## 5. Android release

```powershell
flutter build apk --release            # single APK
flutter build appbundle --release      # Play Store bundle
```

Output: `build\app\outputs\flutter-apk\app-release.apk` or
`build\app\outputs\bundle\release\app-release.aab`.

Release signing is not configured in the repository (no keystore is committed). Create
`android/key.properties` and a keystore following the Flutter signing guide before publishing; without
it Flutter builds with the debug key, which is not suitable for distribution.

## 6. Combined

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\build_all.ps1
```

Runs analyze, tests, then both release builds and stops at the first failure.

## 7. Data and backups

- Database: `edora.db` in the platform application-support directory, created and migrated on first run.
- Attachments: `attachments/` beside the database.
- Backups: `.edubackup` files written from Settings → Backup (default: `backups/` under app support).
- Restore is staged, validated (manifest, SHA-256, SQLite integrity check) and requires confirmation;
  the app then asks the user to restart.

## 8. Troubleshooting

| Symptom | Cause / fix |
|---|---|
| `Target of URI doesn't exist: 'package:...'` | run `flutter pub get` |
| Windows build: `cl.exe not found` | install VS 2022 C++ workload |
| Android build: `SDK location not found` | set `ANDROID_HOME` or install Android Studio |
| App opens on the setup wizard | first run: create the administrator and academic session |
| Restored data not visible | close and reopen EDORA (restore is applied on next start) |
