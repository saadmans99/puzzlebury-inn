# PuzzleProto (prototype name, real name TBD)

2D multi-type brain-teaser game for Android (Google Play), built with Godot 4 + GDScript.
Everything for the project lives in this folder.

## RESUME HERE
1. Read `PROGRESS.md` (current step, next action, checklist).
2. **Re-verify reality, not the log**: for every step marked done, check its evidence
   (tool `--version`, files exist, `git log`, `adb devices`, tests pass). Redo anything that fails.
3. A step marked `STARTED` with no completion was interrupted: clean partial files, repeat it.
4. Full plan: `docs/PLAN.md`. User change requests: `docs/FEEDBACK.md`. Decisions: `docs/DECISIONS.md`.

## Layout
- `docs/`       plan, environment record, decisions, feedback
- `toolchain/`  portable tools + re-runnable setup scripts (git-ignored except scripts)
- `game/`       Godot project
- `builds/`     APK/AAB outputs (git-ignored)
- `secrets/`    signing keystore (git-ignored, back up elsewhere)

Test device: Samsung S22 Ultra only. Support floor: Android 7.0 (API 24).

## Build and run on the phone
Connect the S22 Ultra by USB (unlocked, USB debugging on), then double-click `deploy.cmd`.
