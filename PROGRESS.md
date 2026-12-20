# PROGRESS (single source of truth; update right after each step)

**Current step:** Phase 0 DONE (tag phase-0-done). Next: Phase 1 look-and-feel prototype (seating puzzle)
**Next action:** expand Phase 1 into steps in this file, then build the style guide + one seating puzzle
**In-flight (STARTED, not finished):** none

Convention: `STARTED: <step>` is written before long steps (downloads/installs/exports); `[x]` only after the evidence check passes.

## Phase 0: Toolchain and "hello phone"
- [x] 0.1 Create F:\PuzzleProto skeleton, README, PROGRESS, docs/PLAN.md copy, git init  (evidence: folder + `git log`)
- [x] 0.2 Record existing environment in docs/ENVIRONMENT.md
- [x] 0.3 Godot 4.8-stable editor (self-contained, toolchain/godot) + export templates 4.8.stable  (evidence: `godot --version`, editor_data/export_templates/4.8.stable/version.txt)
- [x] 0.4 JDK 17 in toolchain/jdk17  (evidence: `java -version`) -> 17.0.21.1+2 at toolchain/jdk17/jdk-17.0.21.1+2
- [x] 0.5 Android SDK (cmdline-tools, platform-tools, build-tools, platform, NDK per Godot docs) in toolchain/android-sdk  (evidence: `adb --version`, `sdkmanager --list_installed`) -> installed via Android CLI: build-tools 36.1.0, platforms android-36, ndk 29.0.14206865, cmake 3.22.1, platform-tools 37.0.3 (evidence: `android sdk list`)
- [x] 0.6 Godot editor settings -> toolchain JDK17 + android-sdk; debug keystore at toolchain/godot/editor_data/keystores/debug.keystore (alias androiddebugkey / pass android)
- [x] 0.7 Create game/ project (placeholder name, Compatibility renderer, portrait 1080x1920, minSdk 24, arm64+armv7)  (evidence: headless --import OK)
- [x] 0.8 Hello scene with a test button; export debug APK to builds/debug  (evidence: builds/debug/puzzleproto-debug.apk 53 MB debug; aapt2: minSdk 24, target 36, arm64-v8a + armeabi-v7a, portrait)
- [x] 0.9 S22 Ultra: enable Developer options + USB debugging, `adb devices` lists it  (needs user)  (S22 Ultra = SM-S908U, device, USB mode "Transfer files", Auto Blocker off)
- [x] 0.10 Install + run APK on S22 Ultra; one-command redeploy script toolchain/scripts/deploy.ps1  (evidence: cold deploy 23 s, app focused, 0 crashes; also F:PuzzleProtodeploy.cmd double-click)
- [x] 0.11 Tag `phase-0-done`; update memory note

## Phase 1: Look and feel prototype (seating puzzle)  [not started]
## Phase 2: Puzzle engine + who's-fibbing + code lock  [not started]
## Phase 3: Riddles/patterns + game shell  [not started]
## Phase 4: Art, animation, sound polish  [not started]
## Phase 5: Content and balance  [not started]
## Phase 6: Hardening and compatibility (emulator matrix)  [not started]
## Phase 7: Play Store prep and closed test (naming decided before this)  [not started]
## Phase 8/9: Optional iOS web app; post-launch  [not started]
