# QA: desktop screenshots of every level (initial state) at a phone-like window size.
# Usage: powershell -File qa-shots.ps1 -Res 720x1544 -Out builds\qa\tall [-Extra "--hint=2"]
param([string]$Res = '720x1544', [string]$Out = (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'builds\qa\tall'), [string]$Extra = '', [string]$Only = '')
$root  = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$godot = Join-Path $root 'toolchain\godot\Godot_v4.8-stable_win64_console.exe'
$game  = Join-Path $root 'game'
New-Item -ItemType Directory -Force $Out | Out-Null
$counts = @{}
foreach ($t in "seating", "fibbing", "lock", "library") { $counts[$t] = (Get-Content (Join-Path $game "levels\$t.json") -Raw | ConvertFrom-Json).Count }
$prefix = @{ seating = 's'; fibbing = 'f'; lock = 'k'; library = 'b' }   # same letters as the level ids
foreach ($type in 'seating', 'fibbing', 'lock', 'library') {
    if ($Only -and $Only -ne $type) { continue }
    for ($i = 1; $i -le $counts[$type]; $i++) {
        $shot = ('{0}/{1}{2:D2}.png' -f ($Out -replace '\\', '/'), $prefix[$type], $i)
        $args = @('--path', $game, '--resolution', $Res, '--', "--type=$type", "--level=$i", "--shot=$shot", '--wait=1.6')
        if ($Extra) { $args += $Extra.Split(' ') }
        & $godot @args *> $null
    }
}
"done: $Out"
