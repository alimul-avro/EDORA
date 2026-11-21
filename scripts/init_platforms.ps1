$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_common.ps1')

Push-Location $ProjectRoot
try {
    if (-not (Test-Path (Join-Path $ProjectRoot 'windows')) -or -not (Test-Path (Join-Path $ProjectRoot 'android'))) {
        Write-Host "Generating Windows and Android platform folders (existing files are preserved)..." -ForegroundColor Cyan
        & $Flutter create --platforms=windows,android --project-name edora --org bd.edora .
        if ($LASTEXITCODE -ne 0) { throw "flutter create failed." }
    } else {
        Write-Host "Platform folders already exist; nothing to do." -ForegroundColor Green
    }
} finally {
    Pop-Location
}
