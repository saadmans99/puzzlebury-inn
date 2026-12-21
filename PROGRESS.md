# PROGRESS (single source of truth; update right after each step)

**Current step:** PAUSED (2026-12-22). 0.1.1 (smooth scrolling lists) built, installed on the S22 as an update, pushed to GitHub saadmans99/puzzlebury-inn (public). User plays for a few days, then decides Play Store vs web.
**Next action:** wait for the user. Read docs/HANDOFF.md. Never upload/publish without the user. Commits must NOT carry assistant attribution (user rule).
**In-flight (STARTED, not finished):** none

**UNATTENDED RUN (2026-12-21, finished ~17:35; watchdog disarmed, cron deleted):**
- Do ALL remaining phases 4-9; after EACH phase run the full QA pass from docs/QA.md (tests, bot, screenshots at 2 phone shapes, hand-play new levels, daily timing). User does the final check.
- NO Play Store, uploads, hosting or publishing of any kind until the user is back. Phase 7 = local prep only.
- Shutdown watchdog running (toolchain/scripts/watchdog.ps1, pid in builds/watchdog.pid, log builds/watchdog.log): PC shuts down after 70 min with no project file writes (= stopped by usage limit, reset > 1 h). Disarm with builds/watchdog.disarm when finished.
- Auto-resume check-in: session cron job eacc2317 (every 20 min, fires only when idle). Delete it when finished.
- Phone is not connected: build APKs; install only if `adb devices` shows the S22 Ultra.

Convention: `STARTED: <step>` is written before long steps (downloads/installs/exports); `[x]` only after the evidence check passes.

## Phase 0: Toolchain and "hello phone"
- [x] 0.1 Create F:\PuzzleburyInn skeleton, README, PROGRESS, docs/PLAN.md copy, git init  (evidence: folder + `git log`)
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

## Phase 1: Look and feel prototype (seating puzzle)
- [x] 1.1 Fonts (OFL: Nunito body, Fredoka titles) + palette + global theme autoload
- [x] 1.2 Seating logic (pure GDScript): model, rule evaluation, solver (unique-solution count), generator; headless test runner  (evidence: tests/run_tests.gd 6/6 pass)
- [x] 1.3 Generate + pick ~8 ramped levels -> game/levels/seating.json (each verified unique by tests)  (tools/gen_levels.gd; review with tools/print_levels.gd)
- [x] 1.4 Guest avatars: procedural vector drawing, color + accessory per guest (colorblind-safe), moods, blink
- [x] 1.5 Puzzle screen: room + table + seats, tray, drag/snap/swap, rule cards with live status
- [x] 1.6 Hint system (broken rule -> wrong seat -> one correct placement) + toast; win celebration (confetti, stars, next)
- [x] 1.7 Level select, save progress (atomic write), Android back button, fade transitions, haptics  (verified on desktop via --level/--solve/--shot debug args)
- [~] 1.8 Deploy to S22 Ultra; scripted taps/drags via adb + screenshots; fix issues  (build installed 2026-12-21; desktop screenshots OK; on-phone scripted test skipped: phone was locked)
- [ ] 1.10 Feedback round 1 (see docs/FEEDBACK.md):
  - [x] a. Cast: ~14 themed characters (names, costumes, traits, personalities, idle faces) in scripts/core/cast.gd + avatar drawing
  - [x] b. Rules: traits + new situations (lamp, plant, facing window, same/other side, near, between, either, crowd, not-across, trait wishes) with reasons
  - [x] c. Logic engine (human-style deduction): grading difficulty, fast solution counting, multi-solution levels (any valid seating wins)
  - [x] d. Generator driven by personalities; 12 levels with smooth climb, head-scratchers at the end; tests  (12 levels, scores 6..87, what-ifs 0..3, 21 trait wishes; tests 7/7)
  - [x] e. UI: guest cards w/ traits + reasons, 2-row tray, bigger catch radius, 3-tier hints (think / nudge / reveal) with badge  (verified with desktop shots: --level/--hint=N/--solve)
  - [~] f. Deploy, verify, hand back to user  (APK built 2026-12-21 01:43; phone was not connected: user runs deploy.cmd)
- [ ] 1.9 GATE: user plays, feedback -> docs/FEEDBACK.md; tag phase-1-done
## Phase 2: Puzzle engine + who's-fibbing + code lock  (started 2026-12-21; user play-tests round 1 in parallel)
- [x] 2.1 Shared PuzzleScreen base (top bar, hint badge, cards, toast, win) + Game level packs per room + menu sections; seating moved onto it  (seating regression-checked by shots; tests 7/7)
- [x] 2.2 Who's Fibbing logic: incident, suspects in a row, statements (culprit / honesty / traits / positions), solver, generator, grading, tests  (8 levels baked: scores 17..98; tests 11/11)
- [x] 2.3 Who's Fibbing screen (Lobby): statement cards w/ live consistency, tap = truth/fib, drag magnifier = accuse, 3-tier hints, win  (desktop shots: f06, f06h2, f03win)
- [x] 2.4 Code Lock logic: clues (guess feedback, sum, even/odd, compare, contains), solver, generator, grading, tests  (8 levels baked: 3->4 digits, scores 26..78; tests 16/16)
- [x] 2.5 Code Lock screen (Safe): padlock with dials, clue notes, digit notes pad, Try, 3-tier hints, open animation  (shots k01, k02, k08h2, k05win)
- [x] 2.6 Bake ~8 ramped levels per new type; tests green  (seating 12, lobby 8, safe 8)
- [~] 2.7 Desktop screenshots of every screen; APK built; hand back (GATE: user plays all three types)  (APK built 2026-12-21; phone not connected: user runs deploy.cmd; GATE pending user play)
## Phase 3: Riddles/patterns + game shell  (started 2026-12-21 while user play-tests)
- [x] 3.1 Pattern puzzle logic ("Library"): number sequences + symbol sequences, multiple choice, rule families, distractors, generator, tests
- [x] 3.2 Riddle puzzle logic: original inn-themed riddle bank, letter-tile answers with decoy letters, tests  (20 riddles; 12 Library levels baked; tests 21/21)
- [x] 3.3 Library screen (both kinds) on PuzzleScreen: choices / letter tiles, 3-tier hints, win  (shots b01, b08, b09h2, b11h2)
- [x] 3.4 Inn map: floors x rooms replaces the flat menu; floors unlock by total stars  (2 floors; first floor opens at 12 stars)
- [x] 3.5 Daily puzzle: date-seeded, random room, generated on device; streak count  (rooms rotate by day; streak; tests)
- [x] 3.6 Settings: haptics on/off, reset progress, about/credits (OFL fonts, Godot MIT)  (vibration on/off, two-tap reset, about)
- [~] 3.7 Shots, tests, APK; GATE: user plays an early-game run  (tests 23/23, desktop shots of every screen; APK built 2026-12-21; GATE pending user play)
- [x] QA pass 1 (docs/QA.md): bot 269 checks, hand-played all 40 levels, 9 fixes  (commit 2f1d2ff)
## Phase 4: Art, animation, sound polish  (started 2026-12-21, unattended run)
- [x] 4.1 Sound effects: synthesized offline (tools/gen_audio.gd -> game/audio/*.wav, no licensing), Sfx autoload, hooked into every screen
- [x] 4.2 Music: 46 s music-box loop synthesized offline (QOA in the APK); settings Sound/Music/Vibration (saved)  (test_audio: levels, no clicks, seamless loop; bot 274)
- [x] 4.3 App icon (launcher + adaptive fg/bg/monochrome) and boot splash, rendered by tools/render_art.gd from the game's own drawing (Inspector Hunch + "?")
- [x] 4.4 Polish: buttons squish, waiting guests/suspects fidget, Lobby prop per incident (mustache, mud, shards...), Safe notepad label
- [x] 4.5 QA pass 2 + APK (docs/QA.md; tests 29, bot 274, APK 54.1 MB)
## Phase 5: Content and balance
- [x] 5.1 Dining Room: 24 levels, score 6->96, what-ifs from level 14, plant wishes (generator option require_tag), hand-solved s09 + s24
- [x] 5.2 Lobby 16 (6 new incidents + props; hand-solved f13-f16), Safe 16 (hand-solved l16), Library 24 (10 new riddles; finale = doubling gaps)
- [x] 5.3 Level sheet 5 columns for 24-level rooms (fits 16:9); SAVE_VERSION 3 (old stars dropped, settings + daily kept); floor gate stays 12 stars
- [x] 5.4 QA pass 3 (docs/QA.md) + APK 54.1 MB
## Phase 6: Hardening and compatibility
- [x] 6.1 Save corruption recovery + type checks (test_save.gd), music pauses with the app, back button covered by the bot
- [x] 6.2 Performance: tools/perf_probe.gd; idle redraws /4, Lobby drag 3x faster, 60 fps cap; release test APK 50.1 MB
- [x] 6.3 Compatibility: emulator impossible without reboot (WHPX off); desktop matrix 16:9, 19.3:9, 21:9, foldable, tablet: OK
- [x] 6.4 Accessibility: colour-blind-safe pattern palette (deltaE 12 -> 24), states have marks/words, targets ~7-8 mm+
- [x] 6.5 QA pass 4 (docs/QA.md) + APK 54.1 MB
## Phase 7: Store prep (LOCAL ONLY: no Play Console, no upload; naming decided by user later)
- [x] 7.1 docs/STORE.md: decisions for the user (name, package id, Smokey's cigar, age group, upload key), listing text, rating + data-safety answers, privacy policy draft
- [x] 7.2 builds/store: 6 phone screenshots (store-shots.ps1, debug --partial/--demo_stars), feature graphic + icon (render_art.gd). Nothing uploaded.
## Phase 8/9: Web build (local only, not hosted); post-launch plan
- [x] 8.1 Web export (preset "Web", single-threaded, installable), tested locally in headless Edge via DevTools (web-check.js): runs, daily works, no console errors. Not hosted. docs/WEB.md
- [x] 9.1 docs/POSTLAUNCH.md (vitals, content updates, releases)
- [x] FINAL: QA pass (tests 32, bot 514, 160 screenshots, web check), APK 0.1.0; docs/HANDOFF.md; watchdog disarmed; cron deleted
## After the unattended run (2026-12-21, user back)
- [x] 0.1.0 installed on the S22 Ultra (debug), ran cleanly
- [x] Name chosen: Puzzlebury Inn; title, app label, package com.saadmans99.puzzleburyinn, docs, scripts, splash/feature/store art, web build renamed; folder F:\PuzzleburyInn
- [x] Release key (secrets/, git-ignored) + toolchain/scripts/build-share.ps1: PuzzleburyInn-0.1.0.apk (arm64, 25.9 MB) and -all-phones (50.2 MB), signature verified; installed on the phone
- [x] QA after rename: tests 32/32, bot 514/514 (bot now ignores the real mouse, waits for transitions)
- [x] GitHub: private repo saadmans99/puzzlebury-inn; history rewritten before the first push so the user is the only contributor
- [x] Repo made public: phone serial scrubbed from history, MIT for code (LICENSE), content all rights reserved (LICENSE-CONTENT.md)
## Play-test round 2 (2026-12-22)
- [x] Long wish lists: drag-to-scroll anywhere on the list (cards included), flick glide, tap = no movement, tapped card glides into view; menu + level sheets scroll the same way (ui/drag_scroll.gd)  (docs/FEEDBACK.md round 2)
- [x] QA: tests 32/32, bot 524/524 at 720x1544 and 720x1280 (10 new scroll/tap checks); tools/list_room.gd: only Dining Room lists overflow; web build re-exported + checked (local only)
- [x] 0.1.1 (versionCode 3): share APKs rebuilt with the release key (0.1.0 ones in builds/share/old); installed on the S22 over 0.1.0 (progress kept). On-phone feel check: user (phone PIN-locked)
