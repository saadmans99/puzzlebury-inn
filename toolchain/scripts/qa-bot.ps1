# QA: let the bot play the whole game in a desktop window; prints the summary. Kills it after -Timeout s.
# Usage: powershell -File qa-bot.ps1 [-Res 720x1544] [-Timeout 900]
param([string]$Res = '720x1544', [int]$Timeout = 900)
$root  = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$godot = Join-Path $root 'toolchain\godot\Godot_v4.8-stable_win64_console.exe'
$out   = Join-Path $root 'builds\qa\bot'
New-Item -ItemType Directory -Force $out | Out-Null
Remove-Item "$out\*.png" -ErrorAction SilentlyContinue
$log = Join-Path $out 'run.log'
$p = Start-Process -FilePath $godot -PassThru -NoNewWindow -RedirectStandardOutput $log -RedirectStandardError "$log.err" `
    -ArgumentList @('--path', (Join-Path $root 'game'), '--resolution', $Res, '--', '--bot', ('--bot_out=' + ($out -replace '\\', '/')))
if (-not $p.WaitForExit($Timeout * 1000)) { $p.Kill(); "TIMEOUT after $Timeout s" }
"exit: $($p.ExitCode)"
Get-Content $log | Select-String -Pattern 'FAIL|QA BOT|^  - '
$errs = Get-Content "$log.err" | Select-String -Pattern 'ERROR' -Context 0, 2
if ($errs) { "--- errors ---"; $errs | Select-Object -First 20 }
