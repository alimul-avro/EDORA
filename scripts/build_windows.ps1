$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_common.ps1')

Push-Location $ProjectRoot
try {
    & $Flutter build windows --release
    if ($LASTEXITCODE -ne 0) {
        throw "Windows release build failed. Install the Visual Studio 'Desktop development with C++' workload and re-run."
    }
    Write-Host "Windows build complete." -ForegroundColor Green
} finally {
    Pop-Location
}
