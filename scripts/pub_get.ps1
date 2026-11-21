$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_common.ps1')

Push-Location $ProjectRoot
try {
    & $Flutter pub get
    if ($LASTEXITCODE -ne 0) { throw "flutter pub get failed." }
} finally {
    Pop-Location
}
