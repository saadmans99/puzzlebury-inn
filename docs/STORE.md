# Store prep (DRAFT, local only)

Nothing here has been submitted, uploaded or published. The user said: hold off with the Play
Store and any publishing until they are back. Everything below waits for their decisions.

## Decisions only the user can make

1. **Game name.** The prototype is "Puzzle Game" / PuzzleProto. Ideas to react to (check each on
   the Play Store and with a trademark search before choosing):
   - Puzzle Inn
   - The Puzzling Inn
   - Riddle Lodge
   - Inn-quisitive
   - Seat & Sleuth
   - Brainy Guesthouse
   - Guests & Riddles
   - The Clever Inn
2. **Package id** (permanent on Play once uploaded), e.g. `com.<yourname>.<gamename>`. Today it
   is `com.placeholder.puzzleproto`. Changing it = edit export_presets.cfg `package/unique_name`.
3. **Smokey's cigar.** Tobacco imagery is a question on the content-rating form (IARC) and can
   raise the age rating. Options: keep it, or restyle Smokey (e.g. a chimney sweep with a sooty
   brush: still "smelly", still funny). One avatar + two text lines to change.
4. **Target age group.** If the chosen ages include children under 13, Google's Families policy
   applies (extra rules). The cartoon look may attract kids; choosing 13+ avoids that program.
5. **Developer account**: $25 one-time; new personal accounts must run a closed test with
   12+ testers for 14 days before production.
6. **Upload key**: Play needs the release build signed with your own upload key (keep it
   forever, backed up). Create it when the name/package are final (see "Release build" below).

## Listing text (drafts)

**Short description (max 80 chars)**
> Seat picky guests, catch the fibber, crack the safe: cozy logic puzzles at an inn.

**Full description**
> Welcome to the inn, where every guest is a puzzle.
>
> 🍽 Dining Room: Cap'n Barnacle wants a window seat, Smokey wants to sit next to Bob, and the
> Duchess won't sit next to anyone dusty. Read every wish and find the seating that makes everyone
> happy. Early tables are a warm-up; the last ones are real head-scratchers.
>
> 🔎 Lobby: someone ate the last slice of cake! Each suspect makes one statement, but some of
> them are fibbing. Work out who's telling the truth, then point the magnifier at the culprit.
>
> 🔐 Safe: a guest forgot their code. Use the clues ("one number is right but in the wrong
> place...") to crack it.
>
> 📚 Library: number patterns, shape sequences and riddles written for the inn's guests.
>
> • 80 puzzles that get harder as you go
> • A new daily puzzle every day, with a streak to keep
> • Hints that nudge you toward the answer before they give anything away
> • Every puzzle is checked to be solvable by logic: no guessing, no timers
> • No ads, no accounts, no internet needed
>
> A cozy, quiet brain teaser for a coffee break.

(Emoji are optional; Play allows them in the description, not in the title.)

## Content rating questionnaire (draft answers)

- Violence: none. Fear: cartoon ghost and vampire guests, friendly, no scary content.
- Sexuality, language, gambling, drugs/alcohol: none.
- Tobacco: **yes, if Smokey keeps his cigar** (see decision 3).
- User interaction / chat / user-generated content: none. Shares location: no.
- Digital purchases: none.

## Data safety form (draft answers)

- Data collected: **none**. Data shared: **none**.
- The game stores progress (stars, settings, daily results) only on the device
  (`user://save.json`). No network access, no analytics, no ads SDK, no accounts.
- Permissions: VIBRATE only (normal permission, for haptics; can be switched off in Settings).

## Privacy policy (draft, needs a public URL when submitting)

> [Game name] does not collect, store or share any personal data. All progress is saved only on
> your device and is deleted when you uninstall the game. The game does not use the internet,
> advertising or analytics. Contact: [your email].

## Store graphics (rendered locally, Phase 7.2; in builds/store/, not committed)

- `icon_1024.png` (scale to 512x512 for Play), `feature_1024x500.png`, and six 1080x1920
  phone screenshots `store_1_dining` ... `store_6_win` taken from the real game mid-play.
- They show the placeholder name. After choosing the name (branding.gd GAME_TITLE), re-render:
  `godot --path game -- --tool=res://tools/render_art.gd` (icons, splash, feature graphic) and
  `powershell -File toolchain\scripts\store-shots.ps1` (screenshots).

## Release build (when the user is back)

- Play wants an Android App Bundle (.aab). Godot builds one with "Use Gradle Build" (installs the
  Android build template; Gradle downloads on first build).
- Sign with the user's upload key (create with keytool, store outside git, back it up).
- Version: `version/code` must go up with every upload; `version/name` is what players see.
