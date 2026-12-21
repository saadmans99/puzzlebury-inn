# Hand-off: unattended run, 2026-12-21 (Phases 4-9 + QA after each)

Build ready: `builds/debug/puzzleproto-debug.apk`, version 0.1.0 (54.2 MB debug).
Install: plug in the S22 Ultra, double-click `F:\PuzzleProto\deploy.cmd` (builds, installs,
launches). The phone was not connected during the run, so this build is not on it yet.

**Your stars reset once** on the first start of this build: the level packs changed (save
version 3). Sound/music/vibration settings and the daily streak are kept.

## What changed
- Phase 4: synthesized sound effects + a music-box loop (Settings: Sound / Music / Vibration),
  app icon (launcher, adaptive, themed) and splash drawn from the game's own art, buttons that
  squish, waiting guests that fidget, a prop for each Lobby case (mustache, mud, shards...),
  a label on the Safe's notepad.
- Phase 5: 80 levels. Dining Room 24 (plants now matter from level 9, "what-if" thinking from
  level 14, the last few are head-scratchers), Lobby 16 (6 new cases), Safe 16, Library 24
  (10 new riddles). Every level checked by the solver; the hardest ones also solved by hand.
- Phase 6: a damaged save can't crash the game; music pauses when the app is in the
  background; battery: the idle game draws ~4x fewer frames and runs at 60 fps; Lobby dragging
  ~3x cheaper; colour-blind-safe Library colours; checked on 16:9, 21:9, foldable and tablet
  shapes.
- Phase 7 (local only): store text drafts, store screenshots + feature graphic in
  `builds/store/`. Nothing uploaded.
- Phase 8/9 (local only): a web version (for iPhones, no Apple fee) that runs in a browser
  on this PC; post-launch plan. Nothing hosted.
- QA after every phase: docs/QA.md (passes 1-4 + final). The bot (tests/qa_bot.gd) plays all
  80 levels through real taps/drags: 514 checks pass. Unit tests 32/32.

## Please check when you play (things a desktop bot can't judge)
1. Sound and music: volume balance on the phone speaker, anything annoying or too quiet.
2. The new icon and splash on your home screen / app drawer (themed icons too, if you use them).
3. Difficulty climb in each room, especially Dining Room 14-24 and Lobby 14-16.
4. Dragging feel in the Dining Room and the Lobby magnifier (performance work was measured on
   desktop; the phone is the real test).
5. Hints: hint 1 should make you think, 2 nudge, 3 reveal (Safe hint 2 was reworked).
6. Drop screenshots of anything odd into `issues/` (or run `pull-issues.cmd`).

## Decisions only you can make (details in docs/STORE.md)
- The real game name and package id (permanent on Play).
- Keep Smokey's cigar? (tobacco imagery can raise the age rating)
- Target age group (under-13 means Google's Families rules).
- When to create the Play developer account and your upload key; when to host the web version.

## Not done, and why
- Android emulator matrix: needs "Windows Hypervisor Platform" turned on + a reboot (would have
  ended the unattended run). How-to in docs/ENVIRONMENT.md.
- App bundle (.aab) for Play: needs your upload key and final name first.
- Real iPhone test of the web version: no iPhone here.
- Known/accepted: on 16:9 phones and tablets the longest Dining Room wish lists need scrolling;
  first-level tips can overlap the windows until the first move; 4 of 6 plant wishes are
  Smokey's ("plants wilt near him").
