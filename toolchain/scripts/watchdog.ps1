# Shutdown watchdog for unattended work (user's instruction, 2026-12-21): if the Claude session
# stops (usage limit) and doesn't come back within ~1 hour, turn the PC off.
# Liveness = newest write time of any project file (game, docs, builds, PROGRESS.md...): real work
# always writes files; failed/empty check-ins don't.
# Disarm: create builds\watchdog.disarm (the script exits). Abort a pending shutdown: shutdown /a
param([int]$IdleMinutes = 70, [int]$CheckMinutes = 5)
$root   = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$log    = Join-Path $root 'builds\watchdog.log'
$disarm = Join-Path $root 'builds\watchdog.disarm'
$pidf   = Join-Path $root 'builds\watchdog.pid'
New-Item -ItemType Directory -Force (Join-Path $root 'builds') | Out-Null
if (Test-Path $pidf) {
    $old = Get-Content $pidf -ErrorAction SilentlyContinue
    if ($old -and (Get-Process -Id $old -ErrorAction SilentlyContinue)) { "already running ($old)"; exit 0 }
}
$PID | Set-Content $pidf
function Log($m) { "{0:yyyy-MM-dd HH:mm:ss}  {1}" -f (Get-Date), $m | Add-Content $log }
Log "armed: shut down after $IdleMinutes min without project activity"
while ($true) {
    if (Test-Path $disarm) { Log 'disarmed'; Remove-Item $pidf -ErrorAction SilentlyContinue; exit 0 }
    $newest = Get-ChildItem $root -Recurse -File -ErrorAction SilentlyContinue |
        Where-Object { $_.FullName -notlike (Join-Path $root 'toolchain\*') -and $_.Name -notlike 'watchdog.*' } |
        Measure-Object -Property LastWriteTime -Maximum
    $idle = ((Get-Date) - $newest.Maximum).TotalMinutes
    if ($idle -ge $IdleMinutes) {
        Log ("no activity for {0:N0} min (last write {1}); shutting down" -f $idle, $newest.Maximum)
        & shutdown.exe /s /t 120 /c "PuzzleProto: the Claude session has been idle for over an hour (usage limit). Shutting down as requested. Run 'shutdown /a' to cancel."
        Remove-Item $pidf -ErrorAction SilentlyContinue
        exit 0
    }
    Start-Sleep -Seconds ($CheckMinutes * 60)
}
