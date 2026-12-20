# User feedback / change requests (append here so they survive interruptions)

## Phase 1 gate, round 1 (build 0.0.1, played 2026-12-21)
1. Art cute enough. UPGRADE GUESTS: themed characters with clever names, not plain colors
   (user examples: pirate "Mr Pirate", cigar guy "Smokey", hard-hat "Bob" (Bob the Builder nod)).
   Each character gets its own idle face in the queue that matches its personality.
2. Wish cards readable, but next-to/across/fireplace/window is not brain-crunching enough.
   - More variables/situations; character TRAITS as reasons (e.g. won't sit next to Smokey: he stinks).
   - Keep current simple wishes for early levels; add situations as levels rise.
   - Levels may allow different correct combinations; any logical seating that makes everyone happy must win.
   - Use logic/maths to build levels; early ones fine as-is; last few should be real head-scratchers, but not absurdly complicated. Smooth difficulty climb.
3. Drag is smooth; clumsy hands miss stools: increase the catch radius a bit.
4. (see 2)
5. Hints must not feed answers. 3 hints per level: hint 1 = make the player think the right way,
   hint 2 = nudge further, hint 3 = answer reveal is fine. Be clever, not literal.
6. Dining room setting fine for now.

### Round 1 changes made (build 0.0.1+r1, 2026-12-21)
- 14 themed guests (Cap'n Barnacle, Smokey, Bob, Granny Purl, Count Fangsworth, Chilly, Chef Gusto, Sir Snooze,
  DJ Wub, Duchess Dazzle, Boo, Whiskers, Achoo Archie, Inspector Hunch), each with costume, idle face, traits, personality.
- Traits (loud, smelly, spooky, furry, frosty, fancy, dusty) + reasons on every personality wish.
- New situations: lamps, plants, facing the window, same/other side, next-to-or-across, between, either/or,
  neighbors on both sides, across from someone with a trait.
- Logic engine grades difficulty like a person solves; 12 levels, scores 6 -> 87, last 4 need 1-3 "what-if" steps.
- Any seating that makes everyone happy wins; early/mid levels have 2 valid seatings, hard ones 1.
- Drop zone ~40% bigger (and counts the finger position too).
- Hints: 1 think (where/how to reason), 2 nudge (glowing candidate seats or the key wish), 3 reveal one guest.

## Built while user play-tests (2026-12-21) - please check these too
- Phase 2: Lobby ("Who's fibbing?": 8 levels) and Safe ("Crack the code": 8 levels), shared screen base.
- Phase 3: Library (number/shape patterns + riddles: 12 levels), inn map menu (ground floor: Lobby, Dining Room;
  first floor: Library, Safe - opens at 12 stars), daily puzzle (rotates rooms, streak), settings (vibration, reset).
- Win screen fix from issues/ (guests drew over the panel).
