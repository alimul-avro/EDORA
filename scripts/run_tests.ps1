$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_common.ps1')

Push-Location $ProjectRoot
try {
    & $Flutter analyze --no-pub
    if ($LASTEXITCODE -ne 0) { throw "Analyzer reported errors." }

    & $Flutter test
    if ($LASTEXITCODE -ne 0) { throw "Tests failed." }
} finally {
    Pop-Location
}
