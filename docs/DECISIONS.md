# Decisions
- 2026-12-20: iPhone 7 constraint dropped. Engine = Godot 4 (GDScript), Compatibility renderer.
- 2026-12-20: Test device = S22 Ultra only; support floor Android 7.0 (API 24); arm64-v8a + armeabi-v7a.
- 2026-12-20: Prototype names only (project "PuzzleProto", in-game "Puzzle Game", package com.placeholder.puzzleproto). Real name chosen after testing, before Phase 7 (package id is permanent on Play).
- 2026-12-20: Free, no ads at launch. iOS only as optional late web-export app (no $99 fee).
- 2026-12-21: Tests use a tiny built-in runner (game/tests/run_tests.gd) instead of the GUT addon: no third-party dependency, same headless command. Can switch to GUT later if needed.
- 2026-12-21: Fonts Nunito (body) + Fredoka (titles), SIL OFL 1.1, license files in game/art/fonts.
- 2026-12-21: Seating levels are generated offline (random seating -> add true wishes until unique -> prune unneeded), then hand-picked by difficulty. Max 2 wishes per guest.
- 2026-12-21: User play-tests round 1 slowly (solo dev) and asked to continue into Phase 2 meanwhile. Shared PuzzleScreen base first so later feedback applies to all puzzle types.
- 2026-12-21: User: stop after Phase 3 (finish 3.x, then hand back; do not start Phase 4).
