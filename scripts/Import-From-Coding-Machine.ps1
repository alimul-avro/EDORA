<#
.SYNOPSIS
    Safely validates and imports an updated EDORA source package from Machine A (the coding machine)
    into the Main PC working workspace.

.DESCRIPTION
    1. Validates the incoming ZIP or extracted package folder.
    2. Verifies TRANSFER_MANIFEST.txt and SHA-256 checksums for every file in CHECKSUMS-SHA256.txt.
    3. Rejects packages containing forbidden local configs, secrets, keystores, or databases.
    4. Checks Git working tree for uncommitted local changes and aborts on conflicts unless overridden.
    5. Creates a full pre-import backup ZIP of the current working source before modifying anything.
    6. Reports added, modified, and removed files.
    7. Preserves main-PC-only local configuration (android/local.properties, android/key.properties,
       *.jks, .env, .git, .tooling).
    8. Copies updated source files safely and deletes removed tracked files only when -ApplyDeletions is passed
       (or reports them clearly for review).
    9. Runs 'flutter pub get' and 'flutter analyze' unless -SkipChecks is specified.

.PARAMETER PackagePath
    Path to the incoming transfer ZIP file or extracted transfer folder containing EDORA-Source,
    TRANSFER_MANIFEST.txt, and CHECKSUMS-SHA256.txt.

.PARAMETER AllowDirtyGit
    Allows proceeding when local Git working tree has uncommitted changes (conflicts on touched files
    will still halt unless -ForceOverwriteConflicts is also provided).

.PARAMETER ForceOverwriteConflicts
    Overwrites files even if they have uncommitted local modifications in Git. Use with caution.

.PARAMETER ApplyDeletions
    Deletes tracked source files that are absent from the validated incoming package. Without this switch,
    removed files are listed as warnings so nothing is deleted unexpectedly.

.PARAMETER SkipChecks
    Skips running 'flutter pub get' and 'flutter analyze' after copying files.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\scripts\Import-From-Coding-Machine.ps1 -PackagePath .\EDORA-Transfer\EDORA-Source-v1.0.0-1-20261121.zip
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$PackagePath,
    [switch]$AllowDirtyGit,
    [switch]$ForceOverwriteConflicts,
    [switch]$ApplyDeletions,
    [switch]$SkipChecks
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_common.ps1')

$resolvedPackage = (Resolve-Path -Path $PackagePath -ErrorAction Stop).Path
$timestamp = (Get-Date).ToUniversalTime().ToString('yyyyMMdd-HHmmss')

function Get-PubspecVersion {
    param([string]$PubspecPath)
    if (-not (Test-Path $PubspecPath)) { return 'unknown' }
    $match = Select-String -Path $PubspecPath -Pattern '^\s*version:\s*([^\s#]+)' | Select-Object -First 1
    if ($match) { return $match.Matches[0].Groups[1].Value.Trim() }
    return 'unknown'
}

Write-Host "== EDORA Portable Source Import ==" -ForegroundColor Cyan
Write-Host "Working Project : $ProjectRoot"
Write-Host "Incoming Package: $resolvedPackage"

# Step 1: Extract ZIP if needed
$tempExtractDir = $null
$packageRoot = $resolvedPackage

if (Test-Path -Path $resolvedPackage -PathType Leaf) {
    if ([System.IO.Path]::GetExtension($resolvedPackage).ToLowerInvariant() -ne '.zip') {
        throw "Incoming file must be a .zip archive or an extracted transfer directory."
    }
    $tempExtractDir = Join-Path ([System.IO.Path]::GetTempPath()) "edora_import_$timestamp"
    New-Item -ItemType Directory -Path $tempExtractDir -Force | Out-Null
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [System.IO.Compression.ZipFile]::ExtractToDirectory($resolvedPackage, $tempExtractDir)
    $packageRoot = $tempExtractDir
}

try {
    # Locate EDORA-Source, manifest, checksums (also handle single nested wrapper folder)
    if (-not (Test-Path (Join-Path $packageRoot 'CHECKSUMS-SHA256.txt'))) {
        $subDirs = Get-ChildItem -Path $packageRoot -Directory
        if ($subDirs.Count -eq 1 -and (Test-Path (Join-Path $subDirs[0].FullName 'CHECKSUMS-SHA256.txt'))) {
            $packageRoot = $subDirs[0].FullName
        }
    }

    $incomingSourceDir = Join-Path $packageRoot 'EDORA-Source'
    $manifestPath      = Join-Path $packageRoot 'TRANSFER_MANIFEST.txt'
    $checksumPath      = Join-Path $packageRoot 'CHECKSUMS-SHA256.txt'
    $changelogPath     = Join-Path $packageRoot 'CHANGELOG_FOR_CODING_AGENT.md'

    if (-not (Test-Path $incomingSourceDir)) { throw "Invalid transfer package: 'EDORA-Source' directory not found." }
    if (-not (Test-Path $manifestPath))      { throw "Invalid transfer package: 'TRANSFER_MANIFEST.txt' not found." }
    if (-not (Test-Path $checksumPath))      { throw "Invalid transfer package: 'CHECKSUMS-SHA256.txt' not found." }

    # Step 2: Verify SHA-256 checksums and manifest completeness
    Write-Host "`n[1/7] Verifying manifest and SHA-256 checksums..." -ForegroundColor Cyan
    $expectedHashes = @{}
    $checksumRawLines = Get-Content -Path $checksumPath -Encoding UTF8 | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }

    foreach ($line in $checksumRawLines) {
        if ($line -match '^([0-9a-fA-F]{64})\s+(.+)$') {
            $hashHex = $Matches[1].ToLowerInvariant()
            $relPath = ($Matches[2].Trim() -replace '\\', '/').TrimStart('/')
            $expectedHashes[$relPath] = $hashHex
        } else {
            throw "Malformed line in CHECKSUMS-SHA256.txt: $line"
        }
    }

    if ($expectedHashes.Count -eq 0) {
        throw "CHECKSUMS-SHA256.txt contains no file entries."
    }

    # Check forbidden paths in incoming package
    $forbiddenRegex = '(^|/)(android/local\.properties|android/key\.properties|\.env(\..+)?)$|(\.jks$|\.keystore$|\.p12$|\.pem$|\.key$|\.db$|\.db-wal$|\.db-shm$|\.edubackup$)'
    $incomingFilesOnDisk = Get-ChildItem -Path $incomingSourceDir -Recurse -File -Force
    $incomingRootLen = $incomingSourceDir.TrimEnd('\', '/').Length + 1
    $diskRelSet = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)

    foreach ($f in $incomingFilesOnDisk) {
        $rel = ($f.FullName.Substring($incomingRootLen) -replace '\\', '/').TrimStart('/')
        if ($rel -match $forbiddenRegex) {
            throw "Import aborted: incoming package contains forbidden local-only or secret file: $rel"
        }
        [void]$diskRelSet.Add($rel)
    }

    $missingFiles = New-Object System.Collections.Generic.List[string]
    $badChecksums = New-Object System.Collections.Generic.List[string]
    foreach ($rel in $expectedHashes.Keys) {
        $fullIncoming = Join-Path $incomingSourceDir ($rel -replace '/', '\')
        if (-not (Test-Path -LiteralPath $fullIncoming)) {
            $missingFiles.Add($rel)
            continue
        }
        $actualHash = (Get-FileHash -LiteralPath $fullIncoming -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($actualHash -ne $expectedHashes[$rel]) {
            $badChecksums.Add($rel)
        }
    }

    $unexpectedFiles = New-Object System.Collections.Generic.List[string]
    foreach ($rel in $diskRelSet) {
        if (-not $expectedHashes.ContainsKey($rel)) {
            $unexpectedFiles.Add($rel)
        }
    }

    if ($missingFiles.Count -gt 0 -or $badChecksums.Count -gt 0 -or $unexpectedFiles.Count -gt 0) {
        if ($missingFiles.Count -gt 0)    { Write-Error "Missing files from package: $($missingFiles -join ', ')" }
        if ($badChecksums.Count -gt 0)    { Write-Error "SHA-256 checksum mismatches: $($badChecksums -join ', ')" }
        if ($unexpectedFiles.Count -gt 0) { Write-Error "Unlisted extra files in EDORA-Source: $($unexpectedFiles -join ', ')" }
        throw "Package integrity verification failed. No working files were modified."
    }
    Write-Host "  Verified $($expectedHashes.Count) files (SHA-256 OK)." -ForegroundColor Green

    # Step 3: Version check
    $currentVersion  = Get-PubspecVersion -PubspecPath (Join-Path $ProjectRoot 'pubspec.yaml')
    $incomingVersion = Get-PubspecVersion -PubspecPath (Join-Path $incomingSourceDir 'pubspec.yaml')
    Write-Host "`n[2/7] Version check: current=$currentVersion -> incoming=$incomingVersion" -ForegroundColor Cyan

    # Step 4: Check Git status and local modifications for conflict detection
    Write-Host "`n[3/7] Checking local Git state and conflicts..." -ForegroundColor Cyan
    $dirtyFiles = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    $gitCmd = Get-Command git -ErrorAction SilentlyContinue
    $hasGit = ($null -ne $gitCmd) -and (Test-Path (Join-Path $ProjectRoot '.git'))

    if ($hasGit) {
        Push-Location $ProjectRoot
        try {
            $porcelain = & git status --porcelain 2>$null
            foreach ($line in $porcelain) {
                if ($line.Length -gt 3) {
                    $p = $line.Substring(3).Trim()
                    if ($p -match ' -> ') { $p = ($p -split ' -> ')[-1].Trim() }
                    $p = ($p.Trim('"') -replace '\\', '/')
                    [void]$dirtyFiles.Add($p)
                }
            }
        } finally {
            Pop-Location
        }

        if ($dirtyFiles.Count -gt 0 -and -not $AllowDirtyGit) {
            Write-Host "Uncommitted local changes detected in working tree:" -ForegroundColor Yellow
            foreach ($df in ($dirtyFiles | Sort-Object)) { Write-Host "  - $df" -ForegroundColor Yellow }
            throw "Import halted to protect uncommitted local changes. Commit or stash your work first, or re-run with -AllowDirtyGit."
        }
    }

    # Compare incoming vs working files
    $addedFiles    = New-Object System.Collections.Generic.List[string]
    $modifiedFiles = New-Object System.Collections.Generic.List[string]
    $unchangedCount = 0
    $conflicts     = New-Object System.Collections.Generic.List[string]

    foreach ($rel in ($expectedHashes.Keys | Sort-Object)) {
        $destFile = Join-Path $ProjectRoot ($rel -replace '/', '\')
        if (-not (Test-Path -LiteralPath $destFile)) {
            $addedFiles.Add($rel)
        } else {
            $localHash = (Get-FileHash -LiteralPath $destFile -Algorithm SHA256).Hash.ToLowerInvariant()
            if ($localHash -ne $expectedHashes[$rel]) {
                $modifiedFiles.Add($rel)
                if ($dirtyFiles.Contains($rel)) {
                    $conflicts.Add($rel)
                }
            } else {
                $unchangedCount++
            }
        }
    }

    # Identify tracked files present locally that are absent from incoming package
    $removedCandidates = New-Object System.Collections.Generic.List[string]
    if ($hasGit) {
        Push-Location $ProjectRoot
        try {
            $tracked = & git ls-files 2>$null
            foreach ($t in $tracked) {
                $tNorm = ($t -replace '\\', '/').TrimStart('/')
                if (-not $expectedHashes.ContainsKey($tNorm)) {
                    $removedCandidates.Add($tNorm)
                }
            }
        } finally {
            Pop-Location
        }
    }

    Write-Host "  Added     : $($addedFiles.Count)"
    Write-Host "  Modified  : $($modifiedFiles.Count)"
    Write-Host "  Unchanged : $unchangedCount"
    Write-Host "  Removed?  : $($removedCandidates.Count)"

    if ($conflicts.Count -gt 0 -and -not $ForceOverwriteConflicts) {
        Write-Host "`nCONFLICTS detected (files modified both locally and in incoming package):" -ForegroundColor Red
        foreach ($c in $conflicts) { Write-Host "  ! $c" -ForegroundColor Red }
        throw "Import halted due to conflicts. Resolve or commit local changes first, or pass -ForceOverwriteConflicts."
    }

    # Step 5: Create full pre-import backup of working source before any overwrite
    Write-Host "`n[4/7] Creating pre-import safety backup of current working source..." -ForegroundColor Cyan
    $backupDir = Join-Path $ProjectRoot '.edora-import-backups'
    if (-not (Test-Path $backupDir)) {
        New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
    }
    $backupZip = Join-Path $backupDir "pre-import-v$($currentVersion -replace '[^0-9A-Za-z._-]','-')-$timestamp.zip"

    Add-Type -AssemblyName System.IO.Compression
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $skipBackupPrefixes = @('.git/', '.dart_tool/', 'build/', '.tooling/', '.freebuff/', '.cloud-attachments/', 'EDORA-Transfer/', '.edora-import-backups/', 'windows/flutter/ephemeral/', 'android/.gradle/', 'android/app/.cxx/')
    $workRootLen = $ProjectRoot.TrimEnd('\', '/').Length + 1
    $workFiles = New-Object System.Collections.Generic.List[object]

    function Collect-BackupFiles {
        param([string]$CurrentDir)
        $entries = Get-ChildItem -LiteralPath $CurrentDir -Force -ErrorAction SilentlyContinue
        foreach ($entry in $entries) {
            if ($null -eq $entry -or [string]::IsNullOrEmpty($entry.FullName)) { continue }
            $rel = ($entry.FullName.Substring($workRootLen) -replace '\\', '/').TrimStart('/')
            if ($entry.PSIsContainer) {
                $dirPrefix = "$rel/"
                $skip = $false
                foreach ($sp in $skipBackupPrefixes) {
                    if ($dirPrefix.StartsWith($sp, [System.StringComparison]::OrdinalIgnoreCase)) { $skip = $true; break }
                }
                if (-not $skip) { Collect-BackupFiles -CurrentDir $entry.FullName }
            } else {
                $workFiles.Add([PSCustomObject]@{ FullName = $entry.FullName; RelPath = $rel })
            }
        }
    }
    Collect-BackupFiles -CurrentDir $ProjectRoot

    $bakArchive = [System.IO.Compression.ZipFile]::Open($backupZip, [System.IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($wf in $workFiles) {
            [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
                $bakArchive,
                $wf.FullName,
                $wf.RelPath,
                [System.IO.Compression.CompressionLevel]::Optimal
            ) | Out-Null
        }
    } finally {
        $bakArchive.Dispose()
    }
    Write-Host "  Safety backup created: $backupZip" -ForegroundColor Green

    # Step 6: Safely copy added and modified files (preserving local-only configs automatically)
    Write-Host "`n[5/7] Applying incoming source updates..." -ForegroundColor Cyan
    foreach ($rel in ($addedFiles + $modifiedFiles)) {
        $src  = Join-Path $incomingSourceDir ($rel -replace '/', '\')
        $dest = Join-Path $ProjectRoot ($rel -replace '/', '\')
        $parent = Split-Path -Parent $dest
        if (-not (Test-Path -LiteralPath $parent)) {
            New-Item -ItemType Directory -Path $parent -Force | Out-Null
        }
        Copy-Item -LiteralPath $src -Destination $dest -Force
    }

    if ($removedCandidates.Count -gt 0) {
        if ($ApplyDeletions) {
            Write-Host "  Removing $($removedCandidates.Count) files absent from incoming package:" -ForegroundColor Yellow
            foreach ($rm in $removedCandidates) {
                $rmPath = Join-Path $ProjectRoot ($rm -replace '/', '\')
                if (Test-Path -LiteralPath $rmPath) {
                    Remove-Item -LiteralPath $rmPath -Force
                    Write-Host "    - Deleted: $rm" -ForegroundColor Yellow
                }
            }
        } else {
            Write-Host "  Note: The following tracked files are not in the incoming package (kept; pass -ApplyDeletions to remove):" -ForegroundColor Yellow
            foreach ($rm in $removedCandidates) { Write-Host "    ? $rm" -ForegroundColor Yellow }
        }
    }

    if (Test-Path $changelogPath) {
        Write-Host "`n--- Incoming CHANGELOG_FOR_CODING_AGENT.md ---" -ForegroundColor DarkCyan
        Get-Content -Path $changelogPath -Encoding UTF8 | Write-Host
        Write-Host "----------------------------------------------" -ForegroundColor DarkCyan
    }

    # Step 7: Restore dependencies and run static analysis
    if (-not $SkipChecks) {
        Push-Location $ProjectRoot
        try {
            Write-Host "`n[6/7] Running flutter pub get..." -ForegroundColor Cyan
            & $Flutter pub get
            if ($LASTEXITCODE -ne 0) { throw "flutter pub get failed." }

            Write-Host "`n[7/7] Running flutter analyze..." -ForegroundColor Cyan
            & $Flutter analyze
            if ($LASTEXITCODE -ne 0) {
                Write-Warning "flutter analyze reported issues (exit code $LASTEXITCODE). Review output above before building."
            } else {
                Write-Host "  flutter analyze passed cleanly." -ForegroundColor Green
            }
        } finally {
            Pop-Location
        }
    } else {
        Write-Host "`n[6-7/7] Skipped flutter pub get / analyze (-SkipChecks)." -ForegroundColor Yellow
    }

    Write-Host "`nImport complete! Next recommended steps:" -ForegroundColor Green
    Write-Host "  1. Review changes: git status && git diff --stat"
    Write-Host "  2. Run tests     : flutter test"
    Write-Host "  3. Build Windows : flutter build windows --release"
    Write-Host "  4. Build Android : flutter build apk --release"
    Write-Host "  5. Commit accepted update: git add -A && git commit -m `"Import coding-machine update v$incomingVersion`""
} finally {
    if ($tempExtractDir -and (Test-Path $tempExtractDir)) {
        Remove-Item -Path $tempExtractDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
