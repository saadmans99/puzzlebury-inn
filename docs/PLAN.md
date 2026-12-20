# Plan: Cozy multi-puzzle brain-teaser game (Android first, Google Play)

## Context
The user wants a 2D brain-teaser game for Google Play. Update from the latest message:
- **The iPhone 7 constraint is dropped.** The tech choice is now free to favour visual quality and good game feel.
- The user will **install builds on their Samsung S22 Ultra**, play, then add/edit/remove features before any Play Store testing. So the plan is built around **short phases, each ending in an installable APK and a "your feedback" gate**.
- Still true: Windows 11, no Mac; the user won't pay the $99 Apple fee (iOS is an optional late phase via free web export, not a store release); Play Store costs $25 once.
- Dev machine today: Node 22, npm 10, Git, Java 21. **Not installed:** Godot, Android Studio/SDK, art/audio tools.
- Design direction (user-confirmed): inspired by "Is This Seat Taken?" (everyday situations with clever rules, cute minimal art), but **an original game**. Real **deduction brain teasers**, not organizing games. **Several puzzle types mixed across levels, harder as you go up** (who-sits-where reasoning, riddles, number puzzles like opening a lock). Daily puzzle and a hint system that never gives the full answer.

## Naming: prototype names only
No real game name yet. The project, folder, and anything in-game that needs a name use **placeholders** until we start testing and pick a name together:
- Project/folder/repo: `PuzzleProto` (`F:\PuzzleProto`).
- In-game title and store-facing text: literal placeholder "Puzzle Game" (single constant in `scripts/core/branding.gd`, so one edit renames everything later).
- Android package id: `com.placeholder.puzzleproto` (a throwaway for sideloaded builds). **The package id becomes permanent once uploaded to Play**, so the final name and id are chosen before Phase 7, and name availability on Play is checked then.
- Placeholder character names ("Guest A", "Guest B", or simple temporary names) and a placeholder app icon, replaced at the naming step.

## Concept (working setting, name TBD)
A cozy inn with quirky guests (the setting is also a placeholder, judged at the Phase 1 gate). Each **floor = a chapter**, each **room = a puzzle** of a different type. Later floors combine types (e.g. a lock code is the leftover clue of a seating puzzle).

| Type | Core deduction | Room |
|---|---|---|
| Guest seating | Place guests so every preference/rule holds; unique solution; rules grow | Dining room |
| Who's fibbing | Statements from guests, some always lie; find the culprit | Lobby |
| Code lock | Crack a 3-5 digit lock from clue lines (one right and in place, one right but misplaced...) | Safe / luggage |
| Riddle & pattern | Word riddles (tile answers), number/shape sequences | Guestbook |
| Mystery switches (post-v1) | Infer wiring with limited flips | Maintenance room |

**Originality guardrails:** own name, characters, palette, rule wording, layouts; don't consult the reference game's levels/art. Avoid a bus/restaurant-seating look in chapter 1.

## Technology choice (changed): Godot 4 + GDScript
Why: best fit for "good visuals + efficient" in 2D. Built-in tweens, particles, shaders, theme-based UI, animation tools, small runtime (~25-35 MB APK), and one-click deploy to a USB-connected phone from Windows. Replaces the earlier web/PWA/Capacitor stack, which only existed to satisfy the iPhone 7.
- **Renderer:** Compatibility (OpenGL) for 2D: lowest battery/GPU load, runs well on the S22 Ultra and low-end phones for the Play audience.
- **Display:** portrait, base 1080x1920, stretch mode `canvas_items`, aspect `expand`, safe-area aware (S22 Ultra is 19.3:9 with a punch-hole).
- **Efficiency rules:** redraw only when something changes (low-processor mode for a static puzzle game), texture atlases, vector art rasterized once at export size, ASTC/ETC2 compression, no per-frame allocations in puzzle logic, 60 fps cap by default (optional 120 Hz later), audio as OGG.
- **Logic separated from UI:** puzzle rules, solver and generator are plain GDScript classes (no scene nodes) so they run headless and are testable. A **solver proves exactly one solution** and scores difficulty; generator output is baked to JSON for story levels, and runs at runtime for the daily puzzle (date-seeded).
- **Tests:** GUT (Godot Unit Test) run headless via `godot --headless`; asserts unique-solution for every shipped level.
- **Saves:** `user://save.json` (progress, stars, settings). No accounts, no backend, no analytics in v1.
- **Monetization (default):** free, no ads in v1; leave a hook for "remove ads"/hint pack later.
- **iOS (optional, late):** Godot web export hosted on GitHub Pages as a home-screen web app. Needs an iOS 16+ phone; tested briefly on the father's iPhone 12 only if wanted. Not on the critical path.

## Tools to install (via winget/installers; I'll do this in Phase 0 after approval)
| Tool | Purpose |
|---|---|
| Godot 4.x stable + export templates | engine, Android/web export |
| JDK 17 (Temurin) | Godot's Android export needs 17 (Java 21 stays for other work) |
| Android Studio (SDK, platform-tools, build-tools, cmdline-tools, NDK as listed in Godot's current Android export docs) | build + `adb` |
| `adb` + USB debugging on S22 Ultra (Developer options) | one-click install/run, logcat |
| GUT addon | unit tests |
| Inkscape (+ Krita optional) | vector characters, rooms, icons (SVG imports crisply) |
| jsfxr/Bfxr, Audacity | sound effects; music from CC0 sources (Kenney, OpenGameArt) with licenses noted |
| VS Code + godot-tools (optional) | script editing |
| Git + GitHub repo | versioning, privacy-policy page via Pages later |

## Single project folder: `F:\PuzzleProto` (everything lives here)
Everything for this project goes in this one folder: game project, docs, plan copy, installers, portable tools, keystore backup, builds. Where a tool allows a custom location (Godot portable, Android SDK, GUT, JDK zip), it is installed **inside** `F:\PuzzleProto\toolchain\` so the folder is self-contained. Tools that must install system-wide (e.g. Android Studio's own installer, if used) have their installer saved in `F:\PuzzleProto\toolchain\installers\` and the exact install path recorded in `docs\ENVIRONMENT.md`. Nothing for this project is written outside it except the project memory note and the Windows-registered Android Studio, if chosen.

```
F:\PuzzleProto\
  README.md                  # what this is, how to resume
  PROGRESS.md                # resume checkpoint log (see below)
  docs\{PLAN.md, ENVIRONMENT.md, DECISIONS.md, FEEDBACK.md}   # PLAN.md = copy of this plan
  toolchain\{godot, jdk17, android-sdk, installers, scripts}  # setup is scripted & re-runnable
  game\                      # Godot project (below)
  builds\{debug, release}    # APK/AAB outputs
  secrets\                   # signing keystore + passwords note (git-ignored, back up elsewhere)
```

Game project layout (`F:\PuzzleProto\game`):

```
project.godot
scripts/puzzles/<type>/{rules.gd, solver.gd, generator.gd}
scripts/core/{levels.gd, progress.gd, hints.gd, daily.gd}
scenes/{puzzles/<type>.tscn, shell/{map,menu,settings}.tscn}
art/ (svg), audio/, themes/
levels/*.json     # baked by tools/gen_levels.gd
tests/            # GUT
```

## Phases (each ends with an APK on your S22 Ultra and a feedback round)
**Phase 0, Toolchain and "hello phone".** Install tools, create repo/project, export a debug APK, run it on the S22 Ultra over USB. Done when a blank scene with a test button runs on your phone and I can redeploy in one command.

**Phase 1, Look and feel prototype (the "is it fun?" check).** Visual style guide (palette, fonts, 4-6 characters, inn room backdrop), one **seating puzzle** end-to-end: drag/snap, rule-satisfied animations, wrong-rule highlight, hint button, win celebration, a few hand-picked levels. *Gate:* you play it, tell me what to add/change/cut, including the art direction and the title/framing.

**Phase 2, Puzzle engine + more types.** Proper rule/solver/generator for seating (uniqueness + difficulty scoring), then **who's-fibbing** and **code lock** with their UIs and tutorial cards. *Gate:* play each type; tune clarity and difficulty.

**Phase 3, Riddles/patterns + game shell.** Riddle/pattern type; inn map with floors and rooms, level progression and unlocks, star rating (fewer hints = more stars), save/load, daily puzzle, settings, a mixed-type ramp (first floors one type per room, later floors combining). *Gate:* play a full early-game run; decide level counts and floor themes.

**Phase 4, Art, animation and sound polish.** Final character set and room art, transitions, particle/juice, SFX + music, haptics, colorblind-safe cues, readable text sizes. *Gate:* visual/audio sign-off.

**Phase 5, Content and balance.** Bake the story levels (target ~100-150 at launch across 4 types, ramped), verify uniqueness in tests, tune hint costs, play through yourself and note spikes/boring stretches. *Gate:* you decide launch content.

**Phase 6, Hardening and compatibility.** Profile on the S22 Ultra (frame time, battery, memory), then run the emulator matrix (API 24 small phone, API 30 mid-range, tablet) and the low-end performance check; cold-start time, APK size, back-button/pause/resume handling, notch/gesture insets, crash-free soak test.

**Phase 7, Play Store prep and testing.** Play Console account ($25), signing key (backed up), signed **AAB**, privacy policy page, Data safety form, content rating, listing assets (icon 512, feature graphic 1024x500, screenshots), **closed test with 12+ testers for 14 days** (required for new personal accounts; recruit early), then production. Check the current target API level requirement then.

**Phase 8, Optional iOS web app** (Godot web export + GitHub Pages) and **Phase 9, post-launch** (mystery-switch type, new floors, optional ads/IAP).

You can reorder, add, or cut any phase at each gate, so you shape the game on your own phone before the Play Store stage. Early phases are short (about a week each part-time); the total is roughly 10-14 weeks to a closed test.

## Verification
- GUT tests: every shipped level has exactly one solution; generators never emit unsolvable/ambiguous puzzles; daily seed is deterministic.
- Each phase: export debug APK, install on S22 Ultra via adb, play the new content, check touch targets (>= 48dp), 60 fps with no hitches, back/pause/resume behaviour.
- Phase 6: Godot profiler + Android GPU/battery check; APK/AAB size under Play limits.
- Phase 7: signed AAB installs, version codes bump, privacy URL live, Play pre-launch report clean, no placeholder text/art.

## Device compatibility (works on any Android phone except very old ones)
- **Only physical test device: your S22 Ultra** (USB debugging, daily play and feedback).
- **Support floor: Android 7.0 (API 24)** and up, which covers roughly 99% of active phones; that is Godot 4's minimum anyway. Phones older than ~2016 are intentionally excluded.
- Export both **arm64-v8a and armeabi-v7a** (32-bit-only phones still exist) in one APK/AAB; add x86_64 only for emulator checks. Play requires 64-bit support, which this satisfies.
- **Compatibility renderer (OpenGL ES 3.0)** and no heavy shaders, so low-end GPUs run it. Performance budget: steady 60 fps on a ~2 GB RAM, entry-level phone; cold start under ~3 s; APK under ~40 MB.
- **Screens:** layouts built with anchors/containers (no hard-coded pixel positions): 16:9 to 21:9 phones, small 5" screens, tall foldables, and tablets (centered play area, no stretch). Safe-area/notch/gesture-bar insets handled. Minimum touch target 48dp.
- **Because there is one real device**, I verify other phones with **Android Studio emulators (AVDs)**: a small low-RAM phone (e.g. 720x1280, API 24), a mid-range (1080x2400, API 30), and a tablet, plus a Godot-side low-end profile test (throttled frame time, small-window run). The Play **pre-launch report** in the closed test also runs the app on a range of real Firebase Test Lab devices, which gives extra coverage.
- No dependence on Google Play Services, internet, or special hardware (works offline, saves locally), which avoids fragmentation problems.

## Defaults I'll use unless you say otherwise
1. Test device is only your S22 Ultra over USB; other phone types are covered by emulators.
2. Free, no ads at launch.
3. No real name yet (placeholders above); the name and the inn setting are decided together after you've tested builds, before Phase 7.
4. Closed-test testers (12+ with Android) are only needed at Phase 7; start thinking about who.

## Interruption safety (token limit or power loss)
Design so any stop is recoverable and the resume point is verified, not assumed:
1. **PROGRESS.md is the single source of truth.** It holds the phase checklist with granular steps, each marked `[ ]` / `[x]` and tagged with a date, plus a "Current step" and "Next action" header. I update it **right after each step finishes**, and write "STARTED: <step>" **before** any long or risky step (downloads, installs, exports), so an interruption shows exactly what was in flight.
2. **Resume protocol (first thing every session):** read README + PROGRESS.md, then **re-verify reality, not the log**: check each completed step's evidence (file exists, tool `--version` works, `git status`/`git log`, APK present and `adb devices` sees the phone, tests pass). If a step marked done fails verification, mark it `[ ]` and redo it; if a "STARTED" step has no completion, treat it as unfinished and clean up partial files (e.g. truncated downloads checked by size/hash) before repeating.
3. **Idempotent setup scripts** in `toolchain\scripts\` (download with hash check, skip if present, resume or restart partial downloads), so rerunning is always safe.
4. **Git checkpoints:** repo at `F:\PuzzleProto`, a commit at the end of every step with a descriptive message; builds/tools/secrets are git-ignored. Phase gates get tags (`phase-0-done`, ...). `FEEDBACK.md` records your change/add/remove requests so they survive a stop.
5. **Memory pointer:** the project memory note records "project at F:\PuzzleProto, read PROGRESS.md first" so a fresh session finds it, even with no conversation context.
6. **No half-writes:** write files in small steps; important JSON (save data, levels) is written to a temp file then renamed.

## First steps after approval
1. Create `F:\PuzzleProto` with README, PROGRESS.md (all phases as checklists, Phase 0 expanded), docs (copy of this plan), and `git init`, **before installing anything**.
2. Update the project memory (drop iPhone 7 constraint, Godot choice, phases, S22 Ultra test device, folder + resume protocol).
3. Begin Phase 0 step by step, updating PROGRESS.md after each step.
