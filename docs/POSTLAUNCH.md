# After launch (plan; nothing set up yet)

The game has no network code, analytics or ads, so post-launch work happens through the Play
Console and new versions of the app.

## Watching quality
- Play Console > Android vitals: crash rate, ANRs (app not responding), slow frames. Godot
  crashes show as native crashes; upload native debug symbols with each release if Play asks.
- Pre-launch report (runs the app on Google's test devices automatically when a build is
  uploaded to a testing track): check its screenshots and crash list for odd screen sizes.
- Reviews: reply to bug reports; ask for the phone model when a layout problem is reported.

## Updating content
- Levels are data (`game/levels/*.json`) baked by the tools in `game/tools/` and checked by
  `game/tests/`. New levels: extend a TARGETS/PLAN list, bake, run tests + `qa-bot.ps1`.
- Keep level ids stable once released: stars are saved by id. Only bump SAVE_VERSION when ids
  change meaning (players lose stars, keep settings and the daily streak).
- The daily puzzle is generated on the phone from the date, so it never runs out.
- Ideas the engine already supports: more rooms (a new PuzzleScreen subclass + a floor in
  Game.FLOORS), more incidents/riddles/guests (data in cast.gd, fib_puzzle.gd,
  library_generator.gd).

## Releases
- Every upload: raise `version/code` in export_presets.cfg, run the full QA pass (docs/QA.md),
  install on the S22 Ultra, then upload the .aab to internal testing first.
- Staged rollout (e.g. 10% -> 50% -> 100%) for anything that touches the save file.

## Later options (only if wanted)
- iPhone/iPad: the web build (Phase 8) can be added to the home screen from Safari; no App Store.
- Money: the user chose free with no ads at launch. A one-time "supporter" purchase or extra
  level packs could be added later without ads.
