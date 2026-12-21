class_name LibraryGenerator
extends RefCounted
## Builds Library levels: number patterns, shape patterns and riddles.

## Riddles written for this game (inn + cast themed). nudge = the "think" hint.
const RIDDLES := [
	{"q": "I have keys but open no doors. Play me at midnight and the whole inn wakes up.", "a": "PIANO", "nudge": "Think music, not locks."},
	{"q": "Tap me on the front desk and someone comes running. Ding!", "a": "BELL", "nudge": "It's sitting on the lobby desk."},
	{"q": "I have a face and two hands, but I can't wave hello. I tick in the lobby all night.", "a": "CLOCK", "nudge": "It tells you when breakfast is."},
	{"q": "Chilly is made of me, and the fireplace is my worst enemy.", "a": "SNOW", "nudge": "It falls from the sky in winter."},
	{"q": "Smokey makes me with every puff. I always go up and never come down.", "a": "SMOKE", "nudge": "Look at the tip of his cigar."},
	{"q": "Guests check in, and guests check out, but I never leave. What am I?", "a": "INN", "nudge": "You're standing in it right now."},
	{"q": "I'm salty and wide, and Cap'n Barnacle's ship rides on my back.", "a": "SEA", "nudge": "He's always watching it through the window."},
	{"q": "Boo is one. You can see right through me, and I say boo at night.", "a": "GHOST", "nudge": "Spooky and see-through."},
	{"q": "I have teeth but never bite. Bob uses me to cut wood.", "a": "SAW", "nudge": "Check Bob's toolbox."},
	{"q": "I open with a code, not a key, and I keep secrets safe.", "a": "SAFE", "nudge": "There's a whole room of puzzles about me."},
	{"q": "Whiskers chases me round the kitchen. I squeak and run.", "a": "MOUSE", "nudge": "Small, grey, loves cheese."},
	{"q": "I hang over the table. Granny Purl knits under my glow.", "a": "LAMP", "nudge": "It lights up a whole column of seats."},
	{"q": "Count Fangsworth hides from me. I rise every morning.", "a": "SUN", "nudge": "It shines through the windows."},
	{"q": "The Duchess wears me on her head when she wants to sparkle.", "a": "TIARA", "nudge": "It went missing once in the lobby!"},
	{"q": "The more you take, the more you leave behind, especially on a muddy lobby carpet.", "a": "FOOTSTEPS", "nudge": "Walk across the room and look back."},
	{"q": "I'm full of holes, yet Chef Gusto cleans every pot with me.", "a": "SPONGE", "nudge": "Squishy, by the kitchen sink."},
	{"q": "I get wetter the more I dry. Every guest room has two of me.", "a": "TOWEL", "nudge": "You use it after a bath."},
	{"q": "I have a spine but no bones, and a hundred pages of stories.", "a": "BOOK", "nudge": "The Library is full of me."},
	{"q": "Inspector Hunch looks through me to make small things big.", "a": "MAGNIFIER", "nudge": "It's what you drag to accuse someone!"},
	{"q": "I'm a slice everyone wanted, but only one guest ate me.", "a": "CAKE", "nudge": "Chef Gusto baked it."},
	{"q": "The more of me there is, the less you can see. Count Fangsworth loves me.", "a": "DARK", "nudge": "It's what you get when the lamps go out."},
	{"q": "I have a neck but no head, and I wear a cork for a hat.", "a": "BOTTLE", "nudge": "Cap'n Barnacle puts ships inside me."},
	{"q": "Chef Gusto stirs me, tastes me, and calls me perfecto. You eat me with a spoon.", "a": "SOUP", "nudge": "Chilly's carrot nose landed in it once."},
	{"q": "I have one eye but I can't see. Granny Purl pulls thread through me.", "a": "NEEDLE", "nudge": "It's tiny, sharp and shiny."},
	{"q": "I float over the inn with no wings, and I cry without eyes.", "a": "CLOUD", "nudge": "Look up at the sky on a rainy day."},
	{"q": "Whiskers naps on me by the fire. I lie on the floor all day and never get tired.", "a": "RUG", "nudge": "The guests wait on one before they're seated."},
	{"q": "Switch me on and the rooms glow. Switch me off and Boo comes out to play.", "a": "LIGHT", "nudge": "Lamps and the sun both give it."},
	{"q": "I have four legs but never walk. The guests eat their dinner on me.", "a": "TABLE", "nudge": "It's in the middle of the Dining Room."},
	{"q": "Every guest gets one, and it only opens their door.", "a": "KEY", "nudge": "It hangs on a hook behind the front desk."},
	{"q": "I'm tall when I'm young and short when I'm old. I light Granny's room at night.", "a": "CANDLE", "nudge": "It has a wick and melts as it burns."},
]

const DECOY_LETTERS := "AEIOURSTLNMDCBHGPK"


static func numbers_level(fams: Array, n: int, middle_blank: bool, rng: RandomNumberGenerator) -> Dictionary:
	for _try in 40:
		var fam: String = fams[rng.randi_range(0, fams.size() - 1)]
		var made := PatternPuzzle.make_numbers(fam, n, rng)
		var terms: Array = made[0]
		if terms.any(func(v): return v < 0 or v > 999):
			continue
		var blank := n - 1 if not middle_blank else rng.randi_range(2, n - 2)
		var right: int = terms[blank]
		# Distractors: near misses and common slips, none of which may fit a simple rule.
		# "Wrong rule" answers first (what you'd get by misreading the pattern), then near misses.
		var prev: int = terms[blank - 1]
		var step: int = terms[1] - terms[0]
		var pool := [prev + step, prev * 2, prev + terms[blank - 2], prev + (prev - terms[blank - 2]) + 1,
			right + step, right - step, right + 1, right - 1, right + 2, right - 2, right + 10]
		SeatingGenerator._shuffle(pool.slice(0, 4), rng)
		var opts := [right]
		for v in pool:
			if opts.size() >= 4:
				break
			if v < 0 or opts.has(v):
				continue
			var test := terms.duplicate()
			test[blank] = v
			if PatternPuzzle.fits_any_number_rule(test):
				continue
			opts.append(v)
		if opts.size() < 4:
			continue
		SeatingGenerator._shuffle(opts, rng)
		return {"kind": "numbers", "family": fam, "terms": terms, "blank": blank, "options": opts,
			"answer": opts.find(right), "explain": made[1]}
	return {}


## Shape sequence where `varying` attributes follow rules (cycles or steps).
static func shapes_level(varying: int, n: int, rng: RandomNumberGenerator) -> Dictionary:
	var attrs := ["shape", "color", "turn", "dots"]
	SeatingGenerator._shuffle(attrs, rng)
	var chosen := attrs.slice(0, varying)
	var shapes := PatternPuzzle.SHAPES.duplicate()
	SeatingGenerator._shuffle(shapes, rng)
	var colors := PatternPuzzle.COLORS.duplicate()
	SeatingGenerator._shuffle(colors, rng)
	var base := {"shape": shapes[0] if not chosen.has("turn") else "triangle", "color": colors[0], "turn": 0, "dots": 1}
	var rules := {}
	var why := []
	for a in chosen:
		match a:
			"shape":
				var cyc := shapes.slice(0, rng.randi_range(2, 3))
				if chosen.has("turn"):
					cyc = ["triangle", "heart", "star"].slice(0, cyc.size())
				rules["shape"] = ["cycle", cyc]
				why.append("the shapes repeat every %d" % cyc.size())
			"color":
				var cyc := colors.slice(0, rng.randi_range(2, 3))
				rules["color"] = ["cycle", cyc]
				why.append("the colors repeat every %d" % cyc.size())
			"turn":
				# Quarter turns only: hearts at 45 degrees read as blobs, squares as diamonds (QA).
				var step: int = [90, 90, -90][rng.randi_range(0, 2)]
				rules["turn"] = ["step", step]
				why.append("each one turns a quarter turn further")
			"dots":
				if rng.randf() < 0.5:
					rules["dots"] = ["step", 1]
					why.append("there is one more dot each time")
				else:
					rules["dots"] = ["cycle", [1, 3, 2]]
					why.append("the dots go 1, 3, 2, then start again")
	var terms := []
	for i in n:
		terms.append(PatternPuzzle.shape_at(rules, base, i))
	var blank := n - 1 if varying < 3 else rng.randi_range(2, n - 1)
	var right: Dictionary = terms[blank]
	# Each distractor gets exactly one attribute wrong.
	var opts := [right]
	var bad_attrs := attrs.duplicate()
	SeatingGenerator._shuffle(bad_attrs, rng)
	for a in bad_attrs:
		if opts.size() >= 4:
			break
		var o: Dictionary = right.duplicate()
		match a:
			"shape": o["shape"] = shapes[(shapes.find(right["shape"]) + 1) % shapes.size()] if right["shape"] != "triangle" else "square"
			"color": o["color"] = colors[(colors.find(right["color"]) + 1) % colors.size()]
			"turn": o["turn"] = posmod(right["turn"] + 180, 360) if right["shape"] in ["triangle", "heart", "star"] else right["turn"]
			"dots": o["dots"] = right["dots"] + 1 if right["dots"] < 4 else right["dots"] - 1
		if not opts.any(func(x): return PatternPuzzle.same_shape(x, o)):
			opts.append(o)
	if opts.size() < 4:
		return {}
	SeatingGenerator._shuffle(opts, rng)
	var answer := -1
	for i in opts.size():
		if PatternPuzzle.same_shape(opts[i], right):
			answer = i
	return {"kind": "shapes", "family": "shapes%d" % varying, "terms": terms, "blank": blank, "options": opts,
		"answer": answer, "explain": " ".join(why.map(func(w: String): return w.substr(0, 1).to_upper() + w.substr(1) + "."))}


static func riddle_level(index: int, decoys: int, rng: RandomNumberGenerator) -> Dictionary:
	var r: Dictionary = RIDDLES[index]
	var letters := []
	for ch in str(r["a"]):
		letters.append(ch)
	# Decoys: different letters that aren't in the answer (QA: GHOST got three extra T's).
	var pool := []
	for ch in DECOY_LETTERS:
		if not letters.has(ch):
			pool.append(ch)
	SeatingGenerator._shuffle(pool, rng)
	letters.append_array(pool.slice(0, decoys))
	SeatingGenerator._shuffle(letters, rng)
	return {"kind": "riddle", "q": r["q"], "a": r["a"], "nudge": r["nudge"], "letters": letters}
