# EDORA — Portable Machine-to-Machine Transfer Workflow

This document defines the repeatable, conflict-safe workflow for moving the EDORA source project between:

- **Machine A (Coding Machine):** Used with an AI coding agent for feature updates, bug fixes, tests, and documentation edits.
- **Machine B (Main PC — `D:\Projects\EDORA`):** Used for Git history management, full Flutter analysis/testing, Android wireless debugging & real-device QA, and compiling Windows + Android release builds.

---

## 1. Canonical Project Structure

```text
EDORA/
├── android/
├── windows/
├── lib/
├── assets/
├── test/
├── integration_test/          (optional, preserved whenever added)
├── docs/
├── scripts/
│   ├── Export-For-Coding-Machine.ps1
│   ├── Import-From-Coding-Machine.ps1
│   ├── build_all.ps1
│   ├── build_android.ps1
│   ├── build_windows.ps1
│   ├── init_platforms.ps1
│   ├── pub_get.ps1
│   ├── run_tests.ps1
│   ├── verify_environment.ps1
│   └── _common.ps1
├── pubspec.yaml
├── pubspec.lock
├── analysis_options.yaml
├── README.md
├── .metadata
└── .gitignore
```

### Always Included in Transfers

- `lib/`, `test/`, `integration_test/` (if present), `assets/`, `android/`, `windows/`, `docs/`, `scripts/`
- `pubspec.yaml`, `pubspec.lock`, `analysis_options.yaml`, `README.md`, `.gitignore`, `.metadata`

### Always Excluded from Transfers

- **Generated build & Flutter cache files:** `.dart_tool/`, `build/`, `.flutter-plugins`, `.flutter-plugins-dependencies`, `.packages`, `windows/flutter/ephemeral/`, `android/.gradle/`, `android/app/.cxx/`
- **IDE & agent-local folders:** `.idea/`, `.vscode/`, `*.iml`, `.tooling/`, `.freebuff/`, `.cloud-attachments/`, `.git/`, `EDORA-Transfer/`, `.edora-import-backups/`
- **Machine-local configs & secrets (NEVER transfer):**
  - `android/local.properties`
  - `android/key.properties`, `*.jks`, `*.keystore`, `*.p12`, `*.pem`, `*.key`
  - `.env`, `.env.*`
  - Pairing codes, passwords, API secrets
  - Runtime databases & school data (`*.db`, `*.db-journal`, `*.db-wal`, `*.db-shm`, `*.edubackup`, `*.log`)

---

## 2. Sending the Project from Main PC (Machine B) → Coding Machine (Machine A)

1. Close EDORA and stop any running `flutter` processes on the Main PC.
2. Ensure local Main PC changes are committed in Git (`git status` is clean).
3. Run the export script from the project root:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\scripts\Export-For-Coding-Machine.ps1
   ```
   *(Optional: pass `-Notes "Describe requested changes"` to pre-populate the handoff changelog.)*
4. This generates a clean package under `EDORA-Transfer\`:
   ```text
   EDORA-Transfer/
   ├── EDORA-Source/
   ├── TRANSFER_MANIFEST.txt
   ├── CHECKSUMS-SHA256.txt
   ├── CHANGELOG_FOR_CODING_AGENT.md
   └── EDORA-Source-v<version>-<timestamp>.zip
   ```
5. Copy the generated versioned `.zip` archive to Machine A.
6. Extract the `.zip` into a **clean** workspace folder on Machine A (do not extract over an old copy).
7. Open the extracted `EDORA-Source\` folder as the project root in the coding agent.
8. Give the coding agent your requested changes together with `CHANGELOG_FOR_CODING_AGENT.md`.
9. Instruct the coding agent to:
   - Modify only the relevant project files.
   - Preserve the existing architecture, approved branding/UI, and `pubspec.lock` (unless a dependency update is explicitly requested).
   - Update unit/database/widget tests and documentation (`docs/`).
   - Never hardcode Machine A absolute paths or commit generated artifacts.

---

## 3. Returning the Updated Project from Coding Machine (Machine A) → Main PC (Machine B)

1. On Machine A, ask the coding agent to prepare the complete updated project source:
   - Include all modified and newly created files.
   - Explicitly list any deleted files in `CHANGELOG_FOR_CODING_AGENT.md`.
   - Run `scripts\Export-For-Coding-Machine.ps1` (or regenerate `TRANSFER_MANIFEST.txt` and `CHECKSUMS-SHA256.txt` over a clean `EDORA-Source\` tree).
   - Package the clean updated `.zip`.
2. Copy the updated `.zip` to Machine B (for example, into `D:\Projects\EDORA\EDORA-Transfer\`).
3. On Machine B, ensure `git status` is clean (commit any Main-PC-only fixes separately first).
4. Run the import and verification script:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\scripts\Import-From-Coding-Machine.ps1 -PackagePath ".\EDORA-Transfer\<updated-archive>.zip"
   ```
   *(If files were intentionally deleted on Machine A and verified in the changelog, pass `-ApplyDeletions`.)*
5. The import script automatically:
   - Verifies every file against `TRANSFER_MANIFEST.txt` and `CHECKSUMS-SHA256.txt`.
   - Rejects any package containing secrets, keystores, `.db` files, or `android/local.properties`.
   - Stops if uncommitted Git changes or file conflicts exist.
   - Creates a timestamped safety backup ZIP under `.edora-import-backups\` before modifying a single file.
   - Preserves Main-PC-only configuration (`android/local.properties`, `android/key.properties`, keystores, `.git/`).
   - Copies updated files and runs `flutter pub get` and `flutter analyze`.
6. Review the diff and commit the accepted update:
   ```powershell
   git status
   git diff --stat
   ```
7. Run the full verification and release build checklist on Machine B:
   ```powershell
   flutter pub get
   flutter analyze
   flutter test
   flutter build windows --release
   flutter build apk --release
   ```
8. Test the Windows release build and install/test the Android APK on the paired device.
9. Commit the verified coding-machine update in Git:
   ```powershell
   git add -A
   git commit -m "Import verified update from coding machine (v<version>)"
   ```

---

## 4. Git Version & Change-Tracking Policy

- **Every accepted Machine A update** gets its own dedicated commit on `main` (e.g., `Import verified coding-machine update: <summary>`).
- **Main-PC-only build/environment fixes** are committed separately (e.g., `Main PC build fix: <summary>`) before running the next `Export-For-Coding-Machine.ps1` so Machine A receives them on the next cycle.
- **Never overwrite uncommitted changes:** `Import-From-Coding-Machine.ps1` refuses to proceed if `git status` is dirty unless `-AllowDirtyGit` is explicitly passed, and always halts on conflicting files unless `-ForceOverwriteConflicts` is passed.
- **Recovery:** Both Git history and `.edora-import-backups\pre-import-*.zip` keep every prior state recoverable.

---

## 5. Critical File-Transfer Rules

1. **Never copy only a single modified `.dart` file** if the change also depends on assets, `pubspec.yaml`/`pubspec.lock`, platform settings, database migrations, or localization files.
2. **Never merge source files manually** without checking their dependencies and running `flutter analyze` + `flutter test`.
3. **Never replace the entire project folder without a backup** — always use `Import-From-Coding-Machine.ps1`.
4. **Never delete `pubspec.lock`** during normal transfers.
5. **Never transfer generated build folders** (`build/`, `.dart_tool/`, `.tooling/`, `windows/flutter/ephemeral/`, `android/.gradle/`).
6. **Never overwrite signing credentials or private configuration** (`android/key.properties`, `*.jks`, `android/local.properties`, `.env`).
7. **Never use a stale ZIP** as the starting point for a new update — always export a fresh ZIP from the latest verified Main PC state.
8. **Always verify `TRANSFER_MANIFEST.txt` and `CHECKSUMS-SHA256.txt`** before importing.

---

## 6. Cross-Platform Data & Backup Workflow (Windows ↔ Android)

EDORA is **offline-first** with independent local SQLite databases on each platform:

- **Windows database location:** `%APPDATA%\bd.edora\edora\edora.db` (resolved via `path_provider`'s `getApplicationSupportDirectory()`), with attachments in `attachments\` and backups in `backups\`.
- **Android database location:** `/data/user/0/bd.edora.edora/files/edora.db` (resolved via `getApplicationSupportDirectory()`), with attachments in `attachments/` and backups in `backups/`.
- **Transferring school data between Windows and Android:**
  1. Open **Settings → Backup** (or Backup screen) on the source device and click **Create Backup** to produce a verified `.edubackup` archive (containing `manifest.json`, `database/edora.db`, SHA-256 checksums, and `attachments/`).
  2. Copy the `.edubackup` file to the target device.
  3. Open **Backup → Restore** on the target device, select the `.edubackup` file, confirm validation and restore, and restart EDORA.
  - Because both platforms share identical SQLite schema v2 (`AppMigrations.currentVersion == 2`), `.edubackup` archives are portable between Windows and Android.
