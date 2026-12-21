# QA log (primary checking before the user's play-test)

How each pass is done (repeat after every phase):
1. `tests/run_tests.gd`: unit tests (logic engines, shipped levels, hints, daily).
2. `toolchain/scripts/qa-bot.ps1`: the bot (`tests/qa_bot.gd`) plays the whole game through real
   tap/drag input: menu, every level of every room, hints, restart, back, swaps, wrong guesses,
   daily, settings, reset. Screenshots in `builds/qa/bot/`.
3. `toolchain/scripts/qa-shots.ps1`: screenshots of every level at 720x1544 (S22 Ultra shape) and
   720x1280 (16:9 phone); `tools/contact_sheet.gd` tiles them for review.
4. Play the levels as a player: dump the level text, solve by hand, judge wording/fairness/ramp.
5. `tools/time_daily.gd`: on-device daily generator timing.

## Pass 1 (2026-12-21, after Phase 3)

Played by hand: all 12 Dining Room, 8 Lobby, 8 Safe, 12 Library levels. Every hand solution
matched the engine; the late Dining Room levels (9, 12) and Safe 8 need real what-if reasoning
and are fair. Bot: 269 checks pass. Daily generator: worst 223 ms (desktop), no fallbacks.

Found and fixed:
- Dining Room hint 1 said "DJ Wub and DJ Wub are linked" (used the first wish, not the one behind
  the deduction). explain() now returns `key`; test walks every hint step of every level.
- Safe hint 2 circled exactly the code's digits (gave the answer away on 3-digit locks). Now it
  marks only what single clues say and points at the next clue to re-read (or two clues that
  share digits, or a number clue). Test: facts true, never the whole code.
- Library: a wrong guess also advanced the hint step, so after 2 wrong guesses the first hint
  press gave the answer. Hint step and star cost are counted separately now.
- Lobby: accusing before marking everyone gave no feedback; a fully marked but wrong case gave
  none either. Now a message says what's missing / doesn't fit (without solving it).
- Daily: room of the day and the streak used UTC while the puzzle seed used the local date
  (UTC+6: room changed at 6 a.m., streak read 0 right after solving). All local now; test added.
- Library 9: hearts turned 45 degrees looked like blobs, a turned square like a diamond. Quarter
  turns only. Riddle decoys: distinct letters not in the answer (GHOST had three extra T's).
  Shape rules explained in short sentences.
- Lobby 5 tip only explained "X is telling the truth" but the level uses "X is fibbing".
- Wish wording: "wants to sit on the same/other side of the table as/from X".
- Wish dots turn red as soon as a wish can't come true any more (both side seats taken, someone
  else in a "between" seat...). Test: a partial seating from a real answer never shows red.
- Daily button used a check mark the bundled fonts don't have (phone would depend on fallback).

Noted, not changed (for content/polish phases):
- 16:9 phones: Dining Room 10-12 wish lists need scrolling while seating guests.
- On 16:9 phones the first-level tips in Dining Room 5/6 overlap the windows/lamp (tip only).
- Plants are drawn but no wish uses them.
- Lobby 7 is about a mustache on the portrait, but the portrait has none.
- The Safe notepad has no label.

## Pass 2 (2026-12-21, after Phase 4: sound, icon, polish)

- Unit tests 29/29 (new test_audio: every sound measured for level and end clicks, music loop
  for silence gaps and seam). It caught a real click at the end of "wrong"; fixed, plus a 6 ms
  fade-out on every effect.
- Bot 274/274 (adds Sound/Music/Vibration switches; music stops/starts with the setting).
- Screenshots of all 40 levels at both phone shapes: no regressions. Lobby incident props checked
  one by one (vase shards and mud prints were first hidden behind the suspects; moved).
- APK 54.1 MB with launcher icon, adaptive icon (foreground/background/monochrome) and splash
  (aapt2 badging + zip listing). Phone not connected: not installed.

## Pass 3 (2026-12-21, after Phase 5: 80 levels)

- Packs: Dining Room 24 (score 6->96, what-ifs from 14), Lobby 16 (17->102), Safe 16 (24->87),
  Library 24. Every level checked by tests (unique/1-2 answers, logic-solvable, ramp, hints).
- Hand-played: Dining Room 9 (plant intro) and 24 (finale), Lobby 13-16, Safe 16, every new
  Library sequence and riddle. All matched the engine; none needs guessing.
  Library 24 changed from plain Fibonacci (too famous for a finale) to doubling gaps.
- Unit tests 29/29 (key-wish test relaxed: "no neighbors"/"neighbors on both sides" involve
  anyone). Bot 513/514; the miss was the bot's own hard-coded "12 levels" (fixed).
- Screenshots: 80 levels x 2 phone shapes + level sheets (24 tiles in 5 columns fit 16:9).
  Fixed: Safe hint 2 named a crossed-out digit as "shared"; turned triangles touched their dots.
- Known/accepted: first-level tips can overlap windows or the last wish chip on 16:9 phones
  until the first move; 4 of 6 plant wishes are Smokey's.

## Pass 4 (2026-12-21, after Phase 6: hardening, performance, compatibility)

- Save file: tests/test_save.gd (garbage, wrong types, old version, round trip): a damaged save
  starts fresh instead of crashing; an old version keeps settings + daily streak. Tests 32/32.
- Performance (tools/perf_probe.gd, desktop; builds/qa/perf.txt):
  - idle redraws per second, before -> after: menu 40.6 -> 9.8, Dining Room 28.3 -> 9.3,
    Lobby 19.8 -> 8.1 (Safe/Library ~0.5). Causes: idle hops too frequent and rendering at the
    screen's full rate; hops are rarer and the game caps at 60 fps.
  - Lobby magnifier drag: 10.7 -> 3.7 ms per frame, draw calls 1604 -> 653 (the highlight
    redrew the whole lobby on every finger move; wallpaper/floor are now tiled textures).
  - Dining Room floorboards in one draw call. Its room still redraws when a dragged guest
    crosses into another stool's zone (~6 ms desktop); accepted (user found dragging smooth).
- Release build test (signed with the debug key via env vars, preset untouched): 50.1 MB,
  not debuggable, minSdk 24, arm64 + armv7. A Play app bundle would give players ~half.
- Compatibility: no emulator (Windows Hypervisor Platform is off; enabling needs a reboot, see
  ENVIRONMENT.md). Desktop matrix instead: 16:9, S22 shape, 21:9, foldable (840x960), tablet
  (768x1024) on menu, Dining Room 24, Lobby 16, Safe 16, Library 23, a win panel: all usable.
  On tablet/foldable the Dining Room wish list shows ~3 guests before scrolling (accepted).
- Accessibility: wish dots have tick/cross marks; Lobby badges have words. Library pattern
  colours simulated for protanopia/deuteranopia: worst pair was deltaE 11.9 (blue/purple),
  palette changed so the worst is 24.0. Level files remapped; re-bake is byte-identical.
- Bot 514/514 over all 80 levels. APK 54.1 MB (debug). Phone not connected.

## Final pass (2026-12-21, after Phases 7-9)

- Unit tests 32/32. Bot 514/514 (all 80 levels through real input, hints, mistakes, back,
  restart, daily, settings, reset). Screenshots of all 80 levels at both phone shapes reviewed.
- Web build: runs in headless Edge (~2 s to start), daily puzzle opens, no console errors.
- APK 0.1.0 (versionCode 2), 54.2 MB debug. Phone not connected: not installed.
- Issues folder: nothing new from the user.

## Pass after play-test round 2 (2026-12-22, 0.1.1)

- Scrolling lists (docs/FEEDBACK.md round 2). `tools/list_room.gd` measures how much of each level's
  card list is out of sight: only Dining Room levels overflow (worst: level 23, 336 px hidden at
  the S22 shape, 732 px at 16:9).
- Bot: 10 new checks. On Dining Room 23: a slow drag that starts on a card moves the list with the
  finger and doesn't glide; a drag is never a tap (no card flash, no guest moves); a flick glides
  on and stops; a tapped cut-off card glides fully into view (no jump) and flashes. On the menu:
  sliding a finger over a room or a level tile opens nothing, the tile springs back, a plain tap
  still opens the level.
- Unit tests 32/32. Bot 524/524 at 720x1544 (S22 shape) and at 720x1280 (16:9). Menu, level and
  settings sheets checked by screenshot (also at a tablet shape: they fit; the list clips, so the
  sheet got inner padding for button shadows).
- Web build re-exported (local only, not hosted): runs in headless Edge, no console errors.
- 0.1.1 share APKs (release key, same certificate) installed on the S22 as an update; the phone is
  PIN-locked, so the feel on the real screen is for the user to check.
