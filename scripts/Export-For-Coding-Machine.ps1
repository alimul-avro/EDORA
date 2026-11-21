<#
.SYNOPSIS
    Exports a clean, portable, verified EDORA source transfer package for Machine A (the coding machine).

.DESCRIPTION
    Prepares a reproducible source archive excluding build outputs, local caches, IDE metadata,
    machine-specific configuration, private signing keys, credentials, and runtime databases.
    Generates:
      - EDORA-Transfer\EDORA-Source\
      - EDORA-Transfer\TRANSFER_MANIFEST.txt
      - EDORA-Transfer\CHECKSUMS-SHA256.txt
      - EDORA-Transfer\CHANGELOG_FOR_CODING_AGENT.md
      - EDORA-Transfer\EDORA-Source-v<version>-<timestamp>.zip

.PARAMETER OutputRoot
    Destination folder for the transfer bundle. Defaults to <ProjectRoot>\EDORA-Transfer.

.PARAMETER Notes
    Optional notes to include in CHANGELOG_FOR_CODING_AGENT.md for the coding agent.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\scripts\Export-For-Coding-Machine.ps1
#>
[CmdletBinding()]
param(
    [string]$OutputRoot = '',
    [string]$Notes = ''
)

$ErrorActionPreference = 'Stop'
$ProjectRoot = Split-Path -Parent $PSScriptRoot

if ([string]::IsNullOrWhiteSpace($OutputRoot)) {
    $OutputRoot = Join-Path $ProjectRoot 'EDORA-Transfer'
}

function Get-PubspecVersion {
    param([string]$PubspecPath)
    $match = Select-String -Path $PubspecPath -Pattern '^\s*version:\s*([^\s#]+)' | Select-Object -First 1
    if ($match) {
        return $match.Matches[0].Groups[1].Value.Trim()
    }
    return '0.0.0'
}

$pubspecPath = Join-Path $ProjectRoot 'pubspec.yaml'
if (-not (Test-Path $pubspecPath)) {
    throw "pubspec.yaml not found at $pubspecPath"
}

$pubspecLockPath = Join-Path $ProjectRoot 'pubspec.lock'
if (-not (Test-Path $pubspecLockPath)) {
    throw "pubspec.lock is missing. Run 'flutter pub get' before exporting so dependency versions remain locked."
}

$appVersion = Get-PubspecVersion -PubspecPath $pubspecPath
$safeVersion = ($appVersion -replace '[^0-9A-Za-z._-]', '-')
$timestamp = (Get-Date).ToUniversalTime().ToString('yyyyMMdd-HHmmss')
$isoUtc = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')

# Excluded directory prefixes (relative to project root, forward-slash normalized)
$excludedDirPrefixes = @(
    '.git/',
    '.dart_tool/',
    '.idea/',
    '.vscode/',
    '.tooling/',
    '.freebuff/',
    '.cloud-attachments/',
    '.pub/',
    '.pub-cache/',
    '.edora-import-backups/',
    'build/',
    'EDORA-Transfer/',
    'windows/flutter/ephemeral/',
    'android/.gradle/',
    'android/app/.cxx/',
    'android/build/'
)

# Excluded exact relative file paths
$excludedExactFiles = @(
    '.packages',
    '.flutter-plugins',
    '.flutter-plugins-dependencies',
    'android/local.properties',
    'android/key.properties',
    '.env'
)

# Excluded file patterns (by filename or extension)
$excludedFileRegex = '(\.iml$|\.jks$|\.keystore$|\.p12$|\.pem$|\.key$|\.db$|\.db-journal$|\.db-wal$|\.db-shm$|\.edubackup$|\.log$|^\.env\..+)'

function Test-ShouldIncludeRelativePath {
    param([string]$RelPath)
    $norm = ($RelPath -replace '\\', '/').TrimStart('/')
    foreach ($prefix in $excludedDirPrefixes) {
        if ($norm.StartsWith($prefix, [System.StringComparison]::OrdinalIgnoreCase)) {
            return $false
        }
    }
    foreach ($exact in $excludedExactFiles) {
        if ($norm.Equals($exact, [System.StringComparison]::OrdinalIgnoreCase)) {
            return $false
        }
    }
    $leaf = Split-Path -Leaf $norm
    if ($leaf -match $excludedFileRegex) {
        return $false
    }
    return $true
}

Write-Host "== EDORA Portable Source Export ==" -ForegroundColor Cyan
Write-Host "Project Root : $ProjectRoot"
Write-Host "App Version  : $appVersion"
Write-Host "Output Root  : $OutputRoot"

# Prepare clean staging layout inside OutputRoot
$stageSourceDir = Join-Path $OutputRoot 'EDORA-Source'
$manifestPath   = Join-Path $OutputRoot 'TRANSFER_MANIFEST.txt'
$checksumPath   = Join-Path $OutputRoot 'CHECKSUMS-SHA256.txt'
$changelogPath  = Join-Path $OutputRoot 'CHANGELOG_FOR_CODING_AGENT.md'
$zipName        = "EDORA-Source-v$safeVersion-$timestamp.zip"
$zipPath        = Join-Path $OutputRoot $zipName

if (-not (Test-Path $OutputRoot)) {
    New-Item -ItemType Directory -Path $OutputRoot -Force | Out-Null
}
if (Test-Path $stageSourceDir) {
    Remove-Item -Path $stageSourceDir -Recurse -Force
}
New-Item -ItemType Directory -Path $stageSourceDir -Force | Out-Null

# Collect eligible files by pruning excluded directories before descending (fast and safe)
$rootPrefixLen = $ProjectRoot.TrimEnd('\', '/').Length + 1
$includedFiles = New-Object System.Collections.Generic.List[object]

function Collect-EligibleFiles {
    param([string]$CurrentDir)
    $entries = Get-ChildItem -LiteralPath $CurrentDir -Force -ErrorAction SilentlyContinue
    foreach ($entry in $entries) {
        if ($null -eq $entry -or [string]::IsNullOrEmpty($entry.FullName)) { continue }
        $rel = $entry.FullName.Substring($rootPrefixLen)
        $relNorm = ($rel -replace '\\', '/').TrimStart('/')
        if ($entry.PSIsContainer) {
            $dirPrefix = "$relNorm/"
            $skipDir = $false
            foreach ($prefix in $excludedDirPrefixes) {
                if ($dirPrefix.Equals($prefix, [System.StringComparison]::OrdinalIgnoreCase) -or
                    $dirPrefix.StartsWith($prefix, [System.StringComparison]::OrdinalIgnoreCase)) {
                    $skipDir = $true
                    break
                }
            }
            if (-not $skipDir) {
                Collect-EligibleFiles -CurrentDir $entry.FullName
            }
        } else {
            if (Test-ShouldIncludeRelativePath -RelPath $relNorm) {
                $includedFiles.Add([PSCustomObject]@{
                    SourcePath = $entry.FullName
                    RelPath    = $relNorm
                    Length     = $entry.Length
                })
            }
        }
    }
}

Collect-EligibleFiles -CurrentDir $ProjectRoot

$sortedFiles = $includedFiles | Sort-Object -Property RelPath

if ($sortedFiles.Count -eq 0) {
    throw "No eligible source files found to export."
}

# Copy staged files and compute SHA-256 checksums
$checksumLines = New-Object System.Collections.Generic.List[string]
$manifestEntries = New-Object System.Collections.Generic.List[string]
[long]$totalBytes = 0

foreach ($item in $sortedFiles) {
    $destPath = Join-Path $stageSourceDir ($item.RelPath -replace '/', '\')
    $destParent = Split-Path -Parent $destPath
    if (-not (Test-Path -LiteralPath $destParent)) {
        New-Item -ItemType Directory -Path $destParent -Force | Out-Null
    }
    Copy-Item -LiteralPath $item.SourcePath -Destination $destPath -Force

    $hash = (Get-FileHash -LiteralPath $destPath -Algorithm SHA256).Hash.ToLowerInvariant()
    $checksumLines.Add("$hash  $($item.RelPath)")
    $manifestEntries.Add(("{0,10}  {1}" -f $item.Length, $item.RelPath))
    $totalBytes += $item.Length
}

# Safety verification: ensure no forbidden secrets/data slipped into staging
$stagedAll = Get-ChildItem -Path $stageSourceDir -Recurse -File -Force
$forbiddenCheck = $stagedAll | Where-Object {
    $_.Name -match '(\.jks$|\.keystore$|\.p12$|\.key$|\.db$|\.edubackup$|^key\.properties$|^local\.properties$|^\.env)'
}
if ($forbiddenCheck) {
    $bad = ($forbiddenCheck | ForEach-Object { $_.FullName }) -join ', '
    throw "Export aborted: forbidden sensitive or local-only file detected in staged copy: $bad"
}

# Gather optional Git metadata
$gitBranch = 'uninitialized'
$gitCommit = 'none'
$gitDirty  = 'unknown'
$gitLogLines = @()
$gitCmd = Get-Command git -ErrorAction SilentlyContinue
if ($gitCmd -and (Test-Path (Join-Path $ProjectRoot '.git'))) {
    Push-Location $ProjectRoot
    try {
        $gitBranch = (& git rev-parse --abbrev-ref HEAD 2>$null) -join ''
        $gitCommit = (& git rev-parse --short HEAD 2>$null) -join ''
        $statusOut = & git status --porcelain 2>$null
        $gitDirty  = if ($statusOut) { 'dirty' } else { 'clean' }
        $gitLogLines = & git log -n 10 --pretty=format:"- %h (%ad) %s" --date=short 2>$null
    } finally {
        Pop-Location
    }
}

# Write TRANSFER_MANIFEST.txt
$manifestHeader = @(
    "EDORA SOURCE TRANSFER MANIFEST"
    "=============================="
    "Project          : EDORA"
    "Version          : $appVersion"
    "Exported At (UTC): $isoUtc"
    "Git Branch       : $gitBranch"
    "Git Commit       : $gitCommit ($gitDirty)"
    "File Count       : $($sortedFiles.Count)"
    "Total Bytes      : $totalBytes"
    "Archive Name     : $zipName"
    ""
    "Excluded Categories:"
    "  - Build outputs and Flutter ephemeral caches (.dart_tool/, build/, windows/flutter/ephemeral/, android/.gradle/, android/app/.cxx/)"
    "  - Local SDKs and IDE state (.tooling/, .idea/, .vscode/, .freebuff/, .cloud-attachments/, *.iml)"
    "  - Local machine config and secrets (android/local.properties, android/key.properties, *.jks, *.keystore, *.key, .env*)"
    "  - Runtime databases and backups (*.db, *.db-journal, *.db-wal, *.db-shm, *.edubackup, *.log)"
    ""
    "Included Files (Size in bytes  Relative Path):"
    "----------------------------------------------"
)
($manifestHeader + $manifestEntries) | Set-Content -Path $manifestPath -Encoding UTF8

# Write CHECKSUMS-SHA256.txt
$checksumLines | Set-Content -Path $checksumPath -Encoding UTF8

# Write CHANGELOG_FOR_CODING_AGENT.md
$recentHistoryBlock = if ($gitLogLines -and $gitLogLines.Count -gt 0) {
    ($gitLogLines -join "`r`n")
} else {
    "- Initial portable export from main PC (v$appVersion)"
}
$notesBlock = if ([string]::IsNullOrWhiteSpace($Notes)) {
    "_(Add specific requested changes or bug reports for this coding session here.)_"
} else {
    $Notes
}

$changelogContent = @"
# EDORA — Handoff & Changelog for Coding Agent (Machine A)

- **Package Version:** ``$appVersion``
- **Exported (UTC):** ``$isoUtc``
- **Git Reference:** ``$gitBranch @ $gitCommit ($gitDirty)``
- **Files Included:** ``$($sortedFiles.Count)``

## Recent History
$recentHistoryBlock

## Requested Changes / Notes
$notesBlock

## Rules for Coding Agent (Machine A)
1. Work inside the extracted ``EDORA-Source/`` directory as the Flutter project root.
2. Preserve existing architecture, approved branding/UI, and ``pubspec.lock`` unless a dependency change is explicitly required.
3. Do NOT hardcode machine-specific absolute paths in source files or scripts.
4. Update automated tests (``test/``) and documentation (``docs/``) for every code change.
5. Before returning the updated project to the Main PC:
   - List all modified, added, and explicitly deleted files in this changelog.
   - Re-run ``scripts/Export-For-Coding-Machine.ps1`` (or regenerate ``TRANSFER_MANIFEST.txt`` and ``CHECKSUMS-SHA256.txt``) to build a clean return ZIP without ``build/``, ``.dart_tool/``, ``.tooling/``, ``android/local.properties``, or ``*.db``.

## Coding Agent Return Summary (fill before zipping back)
- **Modified files:**
- **Created files:**
- **Deleted files:**
- **Tests run:**
"@
Set-Content -Path $changelogPath -Value $changelogContent -Encoding UTF8

# Build versioned ZIP archive containing EDORA-Source + manifest + checksums + changelog
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

if (Test-Path $zipPath) {
    Remove-Item -Path $zipPath -Force
}

$zipArchive = [System.IO.Compression.ZipFile]::Open($zipPath, [System.IO.Compression.ZipArchiveMode]::Create)
try {
    $metaFiles = @(
        @{ Path = $manifestPath;  Entry = 'TRANSFER_MANIFEST.txt' },
        @{ Path = $checksumPath;  Entry = 'CHECKSUMS-SHA256.txt' },
        @{ Path = $changelogPath; Entry = 'CHANGELOG_FOR_CODING_AGENT.md' }
    )
    foreach ($mf in $metaFiles) {
        [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
            $zipArchive,
            $mf.Path,
            $mf.Entry,
            [System.IO.Compression.CompressionLevel]::Optimal
        ) | Out-Null
    }
    foreach ($item in $sortedFiles) {
        $srcFile = Join-Path $stageSourceDir ($item.RelPath -replace '/', '\')
        $entryName = "EDORA-Source/$($item.RelPath)"
        [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
            $zipArchive,
            $srcFile,
            $entryName,
            [System.IO.Compression.CompressionLevel]::Optimal
        ) | Out-Null
    }
} finally {
    $zipArchive.Dispose()
}

$zipSize = (Get-Item $zipPath).Length
$zipSha  = (Get-FileHash -Path $zipPath -Algorithm SHA256).Hash.ToLowerInvariant()

Write-Host ""
Write-Host "Export completed successfully!" -ForegroundColor Green
Write-Host "  Staged Source : $stageSourceDir"
Write-Host "  Manifest      : $manifestPath"
Write-Host "  Checksums     : $checksumPath"
Write-Host "  Changelog     : $changelogPath"
Write-Host "  ZIP Archive   : $zipPath ($zipSize bytes)"
Write-Host "  ZIP SHA-256   : $zipSha"
