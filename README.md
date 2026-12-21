# Puzzlebury Inn

A cozy 2D brain-teaser game for Android, built with Godot 4 + GDScript. Four kinds of logic
puzzle, 80 levels plus a new daily puzzle every day:

- **Dining Room**: seat fussy guests so every wish comes true.
- **Lobby**: who's fibbing, and who did it?
- **Safe**: crack the code from the clues.
- **Library**: number and shape patterns, and riddles.

Every level is generated offline and checked by a logic solver (unique or few answers, no
guessing needed); hints nudge before they reveal. No ads, no accounts, no internet.

Status: test version 0.1.0 (sideloaded APK). Not on Google Play yet.

## License
Source code: MIT (`LICENSE`). Game content (name, characters, art, audio, levels, riddles) is
all rights reserved (`LICENSE-CONTENT.md`).

## Layout
- `game/`       Godot project (scripts, levels, art, audio, tests, offline tools)
- `docs/`       plan, decisions, QA log, store and web notes, hand-off
- `toolchain/`  setup, build, deploy and QA scripts (the tools themselves are not in git)
- `issues/`     screenshots of reported problems
- `builds/`     APK / web outputs (not in git)
- `secrets/`    signing key (not in git; back it up elsewhere)

## Build
- Toolchain: Godot 4.8 (+ export templates), JDK 17, Android SDK. See `docs/ENVIRONMENT.md`;
  `toolchain/scripts/install-android-sdk.ps1` sets up the SDK.
- Phone (USB debugging on): `deploy.cmd` builds, installs and launches the debug APK.
- Shareable APK: `toolchain/scripts/build-share.ps1` (release build signed with the key in
  `secrets/`).
- Tests: `godot --headless --path game -s res://tests/run_tests.gd`; the bot that plays every
  level: `toolchain/scripts/qa-bot.ps1` (see `docs/QA.md`).

## Resuming work
1. Read `PROGRESS.md` (current step, next action, checklist).
2. Re-verify reality, not the log: for steps marked done, check their evidence (tool versions,
   files, `git log`, `adb devices`, tests). A step marked `STARTED` was interrupted: redo it.
3. Plan: `docs/PLAN.md`. Change requests: `docs/FEEDBACK.md`. Decisions: `docs/DECISIONS.md`.

Test device: Samsung S22 Ultra. Supports Android 7.0 (API 24) and newer.
