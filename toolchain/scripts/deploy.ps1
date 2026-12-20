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
& $godot --headless --path (Join-Path $root 'game') --export-debug 'Android' $apk *> (Join-Path $root 'builds\debug\export.log')
if (-not (Test-Path $apk)) { throw "Export failed: see builds\debug\export.log" }
"APK: {0:N1} MB" -f ((Get-Item $apk).Length / 1MB)
if ($NoInstall) { return }

# Start the adb server fully detached. If adb spawns it from this script, the server
# inherits our console/pipe handles and whoever launched the script waits forever.
# Start-Process without -Wait uses ShellExecute, so no handles are inherited.
function Test-AdbServer { try { $c = New-Object Net.Sockets.TcpClient; $c.Connect('127.0.0.1', 5037); $c.Close(); $true } catch { $false } }
if (-not (Test-AdbServer)) {
    Start-Process -FilePath $adb -ArgumentList 'start-server' -WindowStyle Hidden
    for ($i = 0; $i -lt 40 -and -not (Test-AdbServer); $i++) { Start-Sleep -Milliseconds 250 }
}
$devices = & $adb devices | Select-String "`tdevice$"
if (-not $devices) { throw 'No phone found. Plug in the S22 Ultra, unlock it, allow USB debugging.' }
# --no-incremental: incremental install leaves a streaming adb helper running, which hangs callers.
& $adb install -r --no-incremental $apk
$activity = (& $adb shell cmd package resolve-activity --brief $pkg | Select-Object -Last 1).Trim()
& $adb shell am force-stop $pkg
& $adb shell am start -n $activity | Out-Null
"Launched $activity"
