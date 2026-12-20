class_name LockGenerator
extends RefCounted
## Builds "Crack the code" levels with exactly one code:
## random code -> many true clues (code-breaking guesses + number facts)
## -> add clues until one code fits -> drop clues that aren't needed.

const WEIGHTS := {"guess": 4.0, "sum": 1.5, "even": 1.2, "rising": 0.8, "falling": 0.8, "bigger": 1.2,
	"double": 1.5, "odd": 1.0, "even_at": 1.0, "has": 1.0, "lacks": 1.0}


## opts: types (allowed clue types), owner, min_clues, max_clues, need_nothing (a "nothing is right" guess)
static func generate(digits: int, rng: RandomNumberGenerator, opts := {}) -> Dictionary:
	var types: Array = opts.get("types", ["guess"])
	var p := LockPuzzle.new()
	p.digits = digits
	var owners := LockPuzzle.OWNERS.keys()
	p.owner = opts.get("owner", owners[rng.randi_range(0, owners.size() - 1)])

	var pool := range(10)
	SeatingGenerator._shuffle(pool, rng)
	var code := PackedInt32Array(pool.slice(0, digits))

	var cands := []
	if types.has("guess"):
		var seen := {}
		for _k in 60:
			var g := range(10)
			SeatingGenerator._shuffle(g, rng)
			var guess := PackedInt32Array(g.slice(0, digits))
			var fb := LockPuzzle.feedback(guess, code)
			# A guess with everything right in place would give the answer away.
			if fb.x == digits or seen.has(str(guess)):
				continue
			seen[str(guess)] = true
			cands.append({"type": "guess", "g": guess, "right": fb.x, "close": fb.y})
	var s := 0
	var evens := 0
	for v in code:
		s += v
		evens += int(v % 2 == 0)
	if types.has("sum"):
		cands.append({"type": "sum", "n": s})
	if types.has("even"):
		cands.append({"type": "even", "n": evens})
	for t in ["rising", "falling"]:
		if types.has(t) and LockPuzzle.check({"type": t}, code):
			cands.append({"type": t})
	for a in digits:
		for b in digits:
			if a == b:
				continue
			if types.has("bigger") and a < b and LockPuzzle.check({"type": "bigger", "a": a, "b": b}, code):
				cands.append({"type": "bigger", "a": a, "b": b})
			if types.has("bigger") and a < b and LockPuzzle.check({"type": "bigger", "a": b, "b": a}, code):
				cands.append({"type": "bigger", "a": b, "b": a})
			if types.has("double") and code[b] != 0 and code[a] == 2 * code[b]:
				cands.append({"type": "double", "a": a, "b": b})
	for i in digits:
		var t := "odd" if code[i] % 2 == 1 else "even_at"
		if types.has(t):
			cands.append({"type": t, "i": i})
	if types.has("has"):
		cands.append({"type": "has", "d": code[rng.randi_range(0, digits - 1)]})
	if types.has("lacks"):
		for _k in 2:
			var d := rng.randi_range(0, 9)
			if not code.has(d):
				cands.append({"type": "lacks", "d": d})

	var keyed := []
	for c in cands:
		keyed.append([pow(rng.randf(), 1.0 / WEIGHTS[c["type"]]), c])
	keyed.sort_custom(func(x, y): return x[0] > y[0])
	# Optionally start with a "nothing is right" guess (a friendly first foothold).
	if opts.get("need_nothing", false):
		var nothing := keyed.filter(func(k): return k[1]["type"] == "guess" and k[1]["right"] == 0 and k[1]["close"] == 0)
		if nothing.is_empty():
			return {}
		keyed.erase(nothing[0])
		keyed.push_front(nothing[0])

	# Number-fact quota ("the digits add up to 14"...): added first and never pruned,
	# so levels that introduce them really use them.
	var min_facts: int = opts.get("min_facts", 0)
	var protected := []
	for k in keyed.duplicate():
		if protected.size() >= min_facts:
			break
		if k[1]["type"] != "guess":
			p.clues.append(k[1])
			protected.append(k[1])
			keyed.erase(k)
	if protected.size() < min_facts:
		return {}

	var done := p.solutions(2).size() == 1
	for k in keyed:
		if done:
			break
		p.clues.append(k[1])
		done = p.solutions(2).size() == 1
	if not done:
		return {}
	var order := p.clues.filter(func(c): return not protected.has(c))
	SeatingGenerator._shuffle(order, rng)
	for c in order:
		if opts.get("need_nothing", false) and c["type"] == "guess" and c["right"] == 0 and c["close"] == 0 \
				and p.clues.filter(func(x): return x["type"] == "guess" and x["right"] == 0 and x["close"] == 0).size() == 1:
			continue
		var i := p.clues.find(c)
		p.clues.remove_at(i)
		if p.solutions(2).size() != 1:
			p.clues.insert(i, c)
	if p.clues.size() < opts.get("min_clues", 0) or p.clues.size() > opts.get("max_clues", 99):
		return {}
	# Guess clues first (they read like a classic lock puzzle), then the number facts.
	p.clues.sort_custom(func(x, y): return int(x["type"] == "guess") > int(y["type"] == "guess"))
	p.solution = code
	var d := p.to_dict()
	d["stats"] = p.grade()
	return d
