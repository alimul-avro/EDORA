$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_common.ps1')

Write-Host "== EDORA environment check ==" -ForegroundColor Cyan
Write-Host "Project: $ProjectRoot"
Write-Host "Flutter: $Flutter"

& $Flutter --version
if ($LASTEXITCODE -ne 0) { throw "Flutter is not runnable." }

Write-Host "`n== flutter doctor ==" -ForegroundColor Cyan
& $Flutter doctor -v

Write-Host "`n== Host checks ==" -ForegroundColor Cyan
$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
if (Test-Path $vswhere) {
    $vs = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property displayName
    if ($vs) { Write-Host "Visual Studio C++ toolchain: $vs" } else { Write-Warning "Visual Studio found without the Desktop C++ workload (Windows builds will fail)." }
} else {
    Write-Warning "vswhere.exe not found: Visual Studio is probably not installed (Windows release builds unavailable)."
}

if ($env:ANDROID_HOME -or $env:ANDROID_SDK_ROOT) {
    $androidSdk = if ($env:ANDROID_HOME) { $env:ANDROID_HOME } else { $env:ANDROID_SDK_ROOT }
    Write-Host "Android SDK: $androidSdk"
} else {
    Write-Warning "ANDROID_HOME/ANDROID_SDK_ROOT not set (Android builds may be unavailable)."
}

Write-Host "`nReview the doctor output above for any missing component." -ForegroundColor Cyan
