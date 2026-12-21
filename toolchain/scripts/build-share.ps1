# Builds the APKs to send to friends (release builds, signed with the key in secrets\).
#   builds\share\PuzzleburyInn-<version>.apk            64-bit phones (nearly all phones today), smaller
#   builds\share\PuzzleburyInn-<version>-all-phones.apk  also runs on old/cheap 32-bit phones
# Usage: powershell -ExecutionPolicy Bypass -File toolchain\scripts\build-share.ps1
$ErrorActionPreference = 'Stop'
$root  = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$godot = Join-Path $root 'toolchain\godot\Godot_v4.8-stable_win64_console.exe'
$game  = Join-Path $root 'game'
$out   = Join-Path $root 'builds\share'
$keyTxt = Join-Path $root 'secrets\release-key.txt'
if (-not (Test-Path $keyTxt)) { throw 'secrets\release-key.txt not found: the release key is needed to sign.' }
$pw = (Select-String -Path $keyTxt -Pattern '^password: (\S+)').Matches[0].Groups[1].Value
$version = (Select-String -Path (Join-Path $game 'export_presets.cfg') -Pattern '^version/name="([^"]+)"').Matches[0].Groups[1].Value

# Godot reads the release key from these variables, so no password is stored in the project.
$env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH = Join-Path $root 'secrets\puzzleburyinn-release.keystore'
$env:GODOT_ANDROID_KEYSTORE_RELEASE_USER = 'puzzleburyinn'
$env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD = $pw

New-Item -ItemType Directory -Force $out | Out-Null
$builds = [ordered]@{ "PuzzleburyInn-$version.apk" = 'Android share'; "PuzzleburyInn-$version-all-phones.apk" = 'Android' }
$apksigner = Get-ChildItem (Join-Path $root 'toolchain\android-sdk\build-tools') -Recurse -Filter apksigner.bat | Select-Object -First 1
foreach ($name in $builds.Keys) {
    $apk = Join-Path $out $name
    if (Test-Path $apk) { Remove-Item $apk }
    & $godot --headless --path $game --export-release $builds[$name] $apk *> (Join-Path $out "$name.log")
    if (-not (Test-Path $apk)) { throw "Export failed: see builds\share\$name.log" }
    $env:JAVA_HOME = (Get-ChildItem (Join-Path $root 'toolchain\jdk17') -Directory | Select-Object -First 1).FullName
    $cert = & $apksigner.FullName verify --print-certs $apk 2>&1 | Select-String 'certificate SHA-256 digest'
    "{0}  {1:N1} MB  {2}" -f $name, ((Get-Item $apk).Length / 1MB), ($cert -replace '.*digest: ', 'signed, cert SHA-256 ')
}
Remove-Item Env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
