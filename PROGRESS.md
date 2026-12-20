# PROGRESS (single source of truth; update right after each step)

**Current step:** Phase 0 / step 0.5 (Android SDK packages)
**Next action:** when SDK install finishes, verify packages (android sdk list), then 0.8 export APK via toolchain/scripts/deploy.ps1 -NoInstall
**In-flight (STARTED, not finished):** STARTED 0.5 SDK packages via Android CLI (log toolchain/installers/sdk-install2.log; script is re-runnable)

Convention: `STARTED: <step>` is written before long steps (downloads/installs/exports); `[x]` only after the evidence check passes.

## Phase 0: Toolchain and "hello phone"
- [x] 0.1 Create F:\PuzzleProto skeleton, README, PROGRESS, docs/PLAN.md copy, git init  (evidence: folder + `git log`)
- [x] 0.2 Record existing environment in docs/ENVIRONMENT.md
- [x] 0.3 Godot 4.8-stable editor (self-contained, toolchain/godot) + export templates 4.8.stable  (evidence: `godot --version`, editor_data/export_templates/4.8.stable/version.txt)
- [x] 0.4 JDK 17 in toolchain/jdk17  (evidence: `java -version`) -> 17.0.21.1+2 at toolchain/jdk17/jdk-17.0.21.1+2
- [ ] 0.5 Android SDK (cmdline-tools, platform-tools, build-tools, platform, NDK per Godot docs) in toolchain/android-sdk  (evidence: `adb --version`, `sdkmanager --list_installed`)
- [x] 0.6 Godot editor settings -> toolchain JDK17 + android-sdk; debug keystore at toolchain/godot/editor_data/keystores/debug.keystore (alias androiddebugkey / pass android)
- [x] 0.7 Create game/ project (placeholder name, Compatibility renderer, portrait 1080x1920, minSdk 24, arm64+armv7)  (evidence: headless --import OK)
- [ ] 0.8 Hello scene with a test button; export debug APK to builds/debug
- [ ] 0.9 S22 Ultra: enable Developer options + USB debugging, `adb devices` lists it  (needs user)
- [ ] 0.10 Install + run APK on S22 Ultra; one-command redeploy script toolchain/scripts/deploy.ps1
- [ ] 0.11 Tag `phase-0-done`; update memory note

## Phase 1: Look and feel prototype (seating puzzle)  [not started]
## Phase 2: Puzzle engine + who's-fibbing + code lock  [not started]
## Phase 3: Riddles/patterns + game shell  [not started]
## Phase 4: Art, animation, sound polish  [not started]
## Phase 5: Content and balance  [not started]
## Phase 6: Hardening and compatibility (emulator matrix)  [not started]
## Phase 7: Play Store prep and closed test (naming decided before this)  [not started]
## Phase 8/9: Optional iOS web app; post-launch  [not started]
