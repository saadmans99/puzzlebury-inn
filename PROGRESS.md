# PROGRESS (single source of truth; update right after each step)

**Current step:** Phase 0 / step 0.2 (record environment, then install tools)
**Next action:** record existing tool versions in docs/ENVIRONMENT.md, then download Godot 4 (portable) into toolchain/godot
**In-flight (STARTED, not finished):** none

Convention: `STARTED: <step>` is written before long steps (downloads/installs/exports); `[x]` only after the evidence check passes.

## Phase 0: Toolchain and "hello phone"
- [x] 0.1 Create F:\PuzzleProto skeleton, README, PROGRESS, docs/PLAN.md copy, git init  (evidence: folder + `git log`)
- [ ] 0.2 Record existing environment in docs/ENVIRONMENT.md
- [ ] 0.3 Godot 4.x stable + export templates in toolchain/godot  (evidence: `godot --version`)
- [ ] 0.4 JDK 17 in toolchain/jdk17  (evidence: `java -version`)
- [ ] 0.5 Android SDK (cmdline-tools, platform-tools, build-tools, platform, NDK per Godot docs) in toolchain/android-sdk  (evidence: `adb --version`, `sdkmanager --list_installed`)
- [ ] 0.6 Godot editor settings: Java/SDK paths, debug keystore  (evidence: export dialog shows no errors)
- [ ] 0.7 Create game/ project (placeholder name, Compatibility renderer, portrait 1080x1920, minSdk 24, arm64+armv7)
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
