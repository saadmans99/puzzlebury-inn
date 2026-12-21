# Re-runnable: installs/updates the Android SDK packages Godot 4.8 needs, inside the project folder.
# Uses the Android CLI (sdkmanager is deprecated); package list from the Godot 4.8 Android export docs.
# cmdline-tools is NOT in the list: updating it from its own running android.exe fails (file lock).
$ErrorActionPreference = 'Continue'
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)   # the project folder
$env:JAVA_HOME = Join-Path $root 'toolchain\jdk17\jdk-17.0.21.1+2'
$sdk = Join-Path $root 'toolchain\android-sdk'
$cli = Join-Path $sdk 'cmdline-tools\latest\bin\android.exe'
& $cli --sdk=$sdk sdk install platform-tools build-tools/36.1.0 platforms/android-36 ndk/29.0.14206865 cmake/3.22.1
& $cli --sdk=$sdk sdk list
