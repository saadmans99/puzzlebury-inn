# One-command build + install + launch on the connected phone (S22 Ultra).
# Usage:  powershell -ExecutionPolicy Bypass -File F:\PuzzleProto\toolchain\scripts\deploy.ps1 [-NoInstall]
param([switch]$NoInstall)
$ErrorActionPreference = 'Stop'
$root   = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$godot  = Join-Path $root 'toolchain\godot\Godot_v4.8-stable_win64_console.exe'
$adb    = Join-Path $root 'toolchain\android-sdk\platform-tools\adb.exe'
$apk    = Join-Path $root 'builds\debug\puzzleproto-debug.apk'
$pkg    = 'com.placeholder.puzzleproto'

New-Item -ItemType Directory -Force (Split-Path $apk) | Out-Null
if (Test-Path $apk) { Remove-Item $apk }
& $godot --headless --path (Join-Path $root 'game') --export-debug 'Android' $apk
if (-not (Test-Path $apk)) { throw "Export failed: no APK at $apk" }
"APK: {0:N1} MB" -f ((Get-Item $apk).Length / 1MB)
if ($NoInstall) { return }

$devices = & $adb devices | Select-String "`tdevice$"
if (-not $devices) { throw 'No phone found. Plug in the S22 Ultra, unlock it, allow USB debugging.' }
& $adb install -r $apk
& $adb shell monkey -p $pkg -c android.intent.category.LAUNCHER 1 | Out-Null
"Launched $pkg"
