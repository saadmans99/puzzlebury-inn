# Store screenshots (local only, nothing is uploaded): 1080x1920 shots of the real game mid-play.
# Usage: powershell -File store-shots.ps1      -> builds\store\*.png
$root  = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$godot = Join-Path $root 'toolchain\godot\Godot_v4.8-stable_win64_console.exe'
$game  = Join-Path $root 'game'
$out   = (Join-Path $root 'builds\store') -replace '\\', '/'
New-Item -ItemType Directory -Force $out | Out-Null
$shots = [ordered]@{
    '1_dining'  = @('--type=seating', '--level=12', '--partial=0.6', '--wait=1.8')
    '2_lobby'   = @('--type=fibbing', '--level=7', '--partial=0.5', '--wait=1.8')
    '3_safe'    = @('--type=lock', '--level=6', '--partial=1', '--wait=1.8')
    '4_library' = @('--type=library', '--level=17', '--partial=0.5', '--wait=1.8')
    '5_menu'    = @('--demo_stars=9', '--wait=1.8')
    '6_win'     = @('--type=seating', '--level=5', '--solve', '--wait=3.0')
}
foreach ($name in $shots.Keys) {
    $args = @('--path', $game, '--resolution', '1080x1920', '--') + $shots[$name] + @("--shot=$out/store_$name.png")
    & $godot @args *> $null
}
Get-ChildItem $out -Filter 'store_*.png' | ForEach-Object { $_.Name }
