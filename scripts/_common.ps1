$ErrorActionPreference = 'Stop'

<#
  Resolves the Flutter SDK from PATH, then from the optional project-local
  .tooling folder. Shared by the other scripts so none of them hard-code a
  machine path.
#>
$root = Split-Path -Parent $PSScriptRoot

$flutterCommand = Get-Command flutter -ErrorAction SilentlyContinue
if ($flutterCommand) {
    $script:Flutter = $flutterCommand.Source
} else {
    $local = Join-Path $root '.tooling\flutter-sdk\bin\flutter.bat'
    if (Test-Path $local) {
        $script:Flutter = $local
    } else {
        throw "Flutter SDK not found. Install Flutter and add it to PATH, or place a SDK in .tooling\flutter-sdk."
    }
}

$script:ProjectRoot = $root
