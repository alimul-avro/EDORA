$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_common.ps1')

Push-Location $ProjectRoot
try {
    & (Join-Path $PSScriptRoot 'pub_get.ps1')
    & (Join-Path $PSScriptRoot 'run_tests.ps1')
    & (Join-Path $PSScriptRoot 'build_windows.ps1')
    & (Join-Path $PSScriptRoot 'build_android.ps1')
    Write-Host "All checks and builds completed." -ForegroundColor Green
} finally {
    Pop-Location
}
