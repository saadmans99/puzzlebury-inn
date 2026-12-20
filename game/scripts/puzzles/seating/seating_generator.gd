class_name SeatingGenerator
extends RefCounted
## Builds seating puzzles with exactly one solution:
## random seating -> add true wishes until unique -> drop every wish that is not needed.

## Placeholder guests (temporary names until the real cast is designed).
const ROSTER := [
	{"name": "Plum", "color": "#b58ad8", "acc": "beret"},
	{"name": "Mint", "color": "#7fd1ae", "acc": "sprout"},
	{"name": "Coral", "color": "#f28b82", "acc": "bow"},
	{"name": "Sunny", "color": "#f6c85f", "acc": "glasses"},
	{"name": "Sky", "color": "#8ec5f0", "acc": "beanie"},
	{"name": "Peach", "color": "#f7b58b", "acc": "flower"},
	{"name": "Sage", "color": "#a8c686", "acc": "tophat"},
	{"name": "Rose", "color": "#f4a6c6", "acc": "scarf"},
]

## Relative chance of each wish type being offered while building a puzzle.
const WEIGHTS := {"next": 3.0, "across": 3.0, "tag": 2.0, "alone": 2.0, "not_tag": 1.0, "apart": 1.0}


## Returns a level dictionary, or {} if this attempt failed (caller retries with another seed).
## opts: {types: [...allowed rule types], max_per_guest: int}
static func generate(spec: Dictionary, n_guests: int, rng: RandomNumberGenerator, opts := {}) -> Dictionary:
	var allowed: Array = opts.get("types", WEIGHTS.keys())
	var max_per_guest: int = opts.get("max_per_guest", 2)

	var p := SeatingPuzzle.new()
	p.build_layout(spec)
	if n_guests > p.seat_count():
		return {}

	var roster := ROSTER.duplicate()
	_shuffle(roster, rng)
	for i in n_guests:
		var g: Dictionary = roster[i]
		p.guests.append({"name": g["name"], "color": Color(g["color"]), "acc": g["acc"]})

	var seats := range(p.seat_count())
	_shuffle(seats, rng)
	var pos := PackedInt32Array()
	for i in n_guests:
		pos.append(seats[i])
	var occ := p.occupancy(pos)

	# Every true wish about this seating is a candidate.
	var candidates := []
	var tag_counts := _tag_counts(p)
	for a in n_guests:
		var sa := pos[a]
		for tag in tag_counts:
			# A tag only says something if some but not all seats have it.
			if tag_counts[tag] == 0 or tag_counts[tag] == p.seat_count():
				continue
			if p.seat_tags[sa].has(tag):
				candidates.append(SeatingPuzzle.make_rule("tag", a, -1, tag))
			elif tag != SeatingPuzzle.TAG_END:
				candidates.append(SeatingPuzzle.make_rule("not_tag", a, -1, tag))
		if n_guests < p.seat_count():
			var lonely := true
			for n in p.neighbors[sa]:
				if occ[n] >= 0:
					lonely = false
			if lonely and p.neighbors[sa].size() > 0:
				candidates.append(SeatingPuzzle.make_rule("alone", a))
		for b in range(a + 1, n_guests):
			var sb := pos[b]
			if p.neighbors[sa].has(sb):
				candidates.append(SeatingPuzzle.make_rule("next", a, b))
			else:
				candidates.append(SeatingPuzzle.make_rule("apart", a, b))
			if p.across.size() > sa and p.across[sa] == sb:
				candidates.append(SeatingPuzzle.make_rule("across", a, b))
	candidates = candidates.filter(func(r): return allowed.has(r["type"]))

	# Weighted random order (higher weight tends to come first).
	var keyed := []
	for r in candidates:
		keyed.append([pow(rng.randf(), 1.0 / WEIGHTS[r["type"]]), r])
	keyed.sort_custom(func(x, y): return x[0] > y[0])

	var solver := SeatingSolver.new()
	var unique := false
	for k in keyed:
		p.rules.append(k[1])
		if solver.count_solutions(p) == 1:
			unique = true
			break
	if not unique:
		return {}

	# Remove wishes that are not needed, trying them in random order.
	var order := p.rules.duplicate()
	_shuffle(order, rng)
	for r in order:
		var i := p.rules.find(r)
		p.rules.remove_at(i)
		if solver.count_solutions(p) != 1:
			p.rules.insert(i, r)

	_balance_owners(p, max_per_guest)
	var per_guest := _owner_counts(p)
	for g in per_guest:
		if per_guest[g] > max_per_guest:
			return {}

	solver.count_solutions(p)
	p.solution = pos
	var d := p.to_dict()
	d["stats"] = {"rules": p.rules.size(), "nodes": solver.nodes}
	return d


## Pair wishes can be voiced by either guest; spread them so no one has too many.
static func _balance_owners(p: SeatingPuzzle, max_per_guest: int) -> void:
	for _pass in 3:
		var counts := _owner_counts(p)
		for r in p.rules:
			if r["b"] < 0:
				continue
			var a: int = r["a"]
			var b: int = r["b"]
			if counts[a] > counts[b] + 1 or (counts[a] > max_per_guest and counts[b] < max_per_guest):
				r["a"] = b
				r["b"] = a
				counts[a] -= 1
				counts[b] += 1


static func _owner_counts(p: SeatingPuzzle) -> Dictionary:
	var counts := {}
	for g in p.guest_count():
		counts[g] = 0
	for r in p.rules:
		counts[r["a"]] += 1
	return counts


static func _tag_counts(p: SeatingPuzzle) -> Dictionary:
	var counts := {SeatingPuzzle.TAG_WINDOW: 0, SeatingPuzzle.TAG_FIRE: 0, SeatingPuzzle.TAG_END: 0}
	for tags in p.seat_tags:
		for t in tags:
			counts[t] += 1
	return counts


static func _shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
