# Hand-off (2026-12-21): Puzzlebury Inn 0.1.0, project paused for play-testing

The project is paused while the user plays it for a few days and then decides between Google
Play and the web. Nothing has been uploaded or published (the GitHub repo is private).

## Share with friends (Android)
- `builds/share/PuzzleburyInn-0.1.0.apk` (25.9 MB): 64-bit phones, i.e. nearly every phone
  from the last several years. Send this one.
- `builds/share/PuzzleburyInn-0.1.0-all-phones.apk` (50.2 MB): also runs on old/cheap
  32-bit phones. Use it if the first one says "app not installed / not compatible".
- On the friend's phone: open the file, allow "install unknown apps" for the app it was opened
  from (WhatsApp, Files...). Play Protect may warn about an unknown developer: "Install anyway".
- Rebuild after changes: `toolchain/scripts/build-share.ps1`. Raise `version/code` (and
  `version/name`) in `game/export_presets.cfg` first, or phones won't accept it as an update.

## The signing key (important)
`secrets/puzzleburyinn-release.keystore` + password in `secrets/release-key.txt`. Not in git.
**Back both up somewhere safe outside this PC** (e.g. a USB stick or a password manager).
Every future version must be signed with this key, or friends' phones refuse the update. It can
also be your Google Play upload key later.

## On the S22 Ultra
- "Puzzlebury Inn" (com.saadmans99.puzzleburyinn) is installed from the shareable APK.
- The old "Puzzle Game" (com.placeholder.puzzleproto) is still installed beside it; uninstall it
  whenever you like (it's a different app now).
- `deploy.cmd` installs the debug build of the same package. A debug build is signed with a
  different key, so switching between the debug and the shared build needs an uninstall first.

## When you come back
- Read `PROGRESS.md` (resume rules), then decide: Play Store (docs/STORE.md) or web
  (docs/WEB.md). Drop screenshots of problems into `issues/` (or run `pull-issues.cmd`).
- Still open: Smokey's cigar (age rating), target age group, store account, web hosting,
  emulator testing (docs/ENVIRONMENT.md), small known items in docs/QA.md.

## What the game has (0.1.0)
80 levels (Dining Room 24, Lobby 16, Safe 16, Library 24) + a daily puzzle, 3-step hints,
synthesized sound and music, app icon and splash, settings (sound, music, vibration, reset).
QA: unit tests 32/32; the bot plays all 80 levels through real input (514 checks); history of
every pass in docs/QA.md.
