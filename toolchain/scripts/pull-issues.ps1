# Copies this game's screenshots from the phone (DCIM/Screenshots/*Puzzlebury Inn*) into the project's issues folder.
# Only copies; nothing on the phone is changed or deleted. Existing non-empty files are skipped.
$ErrorActionPreference = 'Stop'
$root   = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$adb    = Join-Path $root 'toolchain\android-sdk\platform-tools\adb.exe'
$dest   = Join-Path $root 'issues'
$remote = '/sdcard/DCIM/Screenshots'

# Start the adb server detached (see deploy.ps1 for why).
function Test-AdbServer { try { $c = New-Object Net.Sockets.TcpClient; $c.Connect('127.0.0.1', 5037); $c.Close(); $true } catch { $false } }
if (-not (Test-AdbServer)) {
    Start-Process -FilePath $adb -ArgumentList 'start-server' -WindowStyle Hidden
    for ($i = 0; $i -lt 40 -and -not (Test-AdbServer); $i++) { Start-Sleep -Milliseconds 250 }
}
if (-not (& $adb devices | Select-String "`tdevice$")) { throw 'No phone found. Plug in the S22 Ultra, unlock it, allow USB debugging.' }

New-Item -ItemType Directory -Force $dest | Out-Null
$files = & $adb shell "ls $remote" | ForEach-Object { $_.Trim() } | Where-Object { $_ -like '*Puzzlebury Inn*' }
$n = 0
foreach ($f in $files) {
    $local = Join-Path $dest $f
    if ((Test-Path $local) -and (Get-Item $local).Length -gt 0) { continue }
    & $adb pull "$remote/$f" "$local" | Out-Null
    $n++
}
"Copied $n new screenshot(s) to $dest"
