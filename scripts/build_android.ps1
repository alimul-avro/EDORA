$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_common.ps1')

Push-Location $ProjectRoot
try {
    & $Flutter build apk --release
    if ($LASTEXITCODE -ne 0) {
        throw "Android release build failed. Install the Android SDK/JDK and set ANDROID_HOME, then re-run."
    }
    Write-Host "Android APK built at build\app\outputs\flutter-apk\app-release.apk" -ForegroundColor Green
} finally {
    Pop-Location
}
