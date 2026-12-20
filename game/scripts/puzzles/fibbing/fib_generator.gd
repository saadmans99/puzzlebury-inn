class_name FibGenerator
extends RefCounted
## Builds "Who's fibbing?" levels with exactly one answer (culprit + fibbers):
## pick incident + suspects, secretly choose the culprit and fibbers, then give each suspect
## a statement with the right truth value (true for honest, false for fibbers), reworking
## statements until only one answer fits.

const WEIGHTS := {"did": 2.0, "not": 3.0, "either": 2.0, "trait": 2.0, "not_trait": 1.5,
	"honest": 2.0, "fibbing": 2.0, "near": 1.5, "far": 1.0, "count": 1.0}


## opts: types (allowed statement types), liars (-1 = unknown), culprit_lies, tries
static func generate(n: int, rng: RandomNumberGenerator, opts := {}) -> Dictionary:
	var types: Array = opts.get("types", WEIGHTS.keys())
	var p := FibPuzzle.new()
	var keys := FibPuzzle.INCIDENTS.keys()
	p.incident = keys[rng.randi_range(0, keys.size() - 1)]
	var victim: String = FibPuzzle.INCIDENTS[p.incident]["victim"]
	var pool := Cast.ids().filter(func(id): return id != victim)
	SeatingGenerator._shuffle(pool, rng)
	for i in n:
		p.suspects.append(pool[i])
	p.liars = opts.get("liars", 1)
	p.culprit_lies = opts.get("culprit_lies", false)

	var c := rng.randi_range(0, n - 1)
	var k: int = p.liars if p.liars >= 0 else rng.randi_range(1, n - 2)
	var order := range(n)
	SeatingGenerator._shuffle(order, rng)
	var fibbers := []
	if p.culprit_lies:
		fibbers.append(c)
	for i in order:
		if fibbers.size() >= k:
			break
		if not fibbers.has(i):
			fibbers.append(i)
	var honest := []
	for i in n:
		honest.append(0 if fibbers.has(i) else 1)

	for i in n:
		p.statements.append(_statement(p, i, c, honest, types, rng))
	# Hill-climb: rework one statement at a time while it lowers the number of answers.
	var answers := p.solutions(50).size()
	for _step in opts.get("tries", 300):
		if answers == 1:
			break
		var i := rng.randi_range(0, n - 1)
		var old: Dictionary = p.statements[i]
		p.statements[i] = _statement(p, i, c, honest, types, rng)
		var now := p.solutions(50).size()
		if now <= answers and now >= 1:
			answers = now
		else:
			p.statements[i] = old
	if answers != 1:
		return {}
	p.solution = {"culprit": c, "liars": fibbers.duplicate()}
	p.solution["liars"].sort()
	var g := p.grade()
	var d := p.to_dict()
	d["stats"] = g
	return d


## A statement by suspect i whose truth (for culprit c, honesty `honest`) matches i's honesty.
static func _statement(p: FibPuzzle, i: int, c: int, honest: Array, types: Array, rng: RandomNumberGenerator) -> Dictionary:
	var want: bool = honest[i] == 1
	var n := p.count()
	var others := range(n).filter(func(x): return x != i)
	var options := []
	for type in types:
		match type:
			"did":
				# An honest culprit confessing makes it trivial; a fibber's false confession is fun.
				if want and c != i:
					options.append(FibPuzzle.make("did", i, c))
				elif not want:
					var x: int = _pick(range(n).filter(func(v): return v != c), rng)
					options.append(FibPuzzle.make("did", i, x))
			"not":
				if want:
					options.append(FibPuzzle.make("not", i, _pick(range(n).filter(func(v): return v != c), rng)))
				else:
					options.append(FibPuzzle.make("not", i, c))
			"either":
				var wrong := range(n).filter(func(v): return v != c)
				if want:
					var y: int = _pick(wrong, rng)
					options.append(FibPuzzle.make("either", i, c, y) if rng.randf() < 0.5 else FibPuzzle.make("either", i, y, c))
				elif wrong.size() >= 2:
					SeatingGenerator._shuffle(wrong, rng)
					options.append(FibPuzzle.make("either", i, wrong[0], wrong[1]))
			"trait", "not_trait":
				var useful := _useful_traits(p)
				if useful.is_empty():
					continue
				var t: String = useful[rng.randi_range(0, useful.size() - 1)]
				var has := p.has_trait(c, t)
				# "trait" is true when the culprit has it; flip for not_trait.
				var true_type := "trait" if has else "not_trait"
				var false_type := "not_trait" if has else "trait"
				var pick := true_type if want else false_type
				if pick == type:
					options.append(FibPuzzle.make(type, i, -1, -1, t))
			"honest", "fibbing":
				var x: int = _pick(others, rng)
				var says_honest: bool = (honest[x] == 1) == want
				var st := "honest" if says_honest else "fibbing"
				if st == type:
					options.append(FibPuzzle.make(type, i, x))
			"near", "far":
				var is_near := absi(c - i) == 1
				var st := ("near" if is_near else "far") if want else ("far" if is_near else "near")
				if st == type:
					options.append(FibPuzzle.make(type, i))
			"count":
				var k := honest.count(0)
				var value := k
				if not want:
					value = _pick(range(1, n).filter(func(v): return v != k), rng)
				options.append(FibPuzzle.make("count", i, -1, -1, "", value))
	if options.is_empty():
		return FibPuzzle.make("not", i, _pick(range(n).filter(func(v): return v != c), rng)) if want else FibPuzzle.make("not", i, c)
	var keyed := []
	for o in options:
		keyed.append([pow(rng.randf(), 1.0 / WEIGHTS[o["type"]]), o])
	keyed.sort_custom(func(a, b): return a[0] > b[0])
	return keyed[0][1]


## Traits that some suspects have and others don't (so they actually narrow things down).
static func _useful_traits(p: FibPuzzle) -> Array:
	var out := []
	for t in Cast.TRAITS:
		var k := 0
		for i in p.count():
			if p.has_trait(i, t):
				k += 1
		if k > 0 and k < p.count():
			out.append(t)
	return out


static func _pick(arr: Array, rng: RandomNumberGenerator):
	return arr[rng.randi_range(0, arr.size() - 1)]
