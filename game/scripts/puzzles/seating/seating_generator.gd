class_name SeatingGenerator
extends RefCounted
## Builds seating levels from the cast's personalities:
##   pick guests -> random seating -> collect every TRUE wish that suits someone
##   -> add wishes until at most `max_solutions` seatings work -> drop unneeded wishes
##   -> grade with SeatingLogic (solved the way a person would).
## Because wishes come from personalities, each has a reason that fits the character.

## Light-hearted reasons for wishes about another guest.
const GENERIC_WHY := {
	"next": ["old friends", "sharing a dessert", "best buddies", "swapping stories"],
	"apart": ["they had a quarrel", "owes them money", "old rivals", "they argue about everything"],
	"across": ["wants to chat", "playing cards", "a staring contest"],
	"not_across": ["can't stand that face", "too awkward", "still not talking"],
	"same_side": ["sharing the bread basket", "wants to whisper"],
	"other_side": ["keeping their distance", "a long story"],
	"near": ["has gossip to share", "wants to chat"],
	"between": ["keeping the peace", "loves being in the middle"],
}

## Relative chance of a candidate wish being tried early (more weight = more common).
const WEIGHTS := {
	"tag": 3.0, "not_tag": 2.0, "either": 1.0,
	"next": 2.0, "apart": 1.0, "across": 2.0, "not_across": 1.0,
	"same_side": 1.0, "other_side": 1.0, "near": 1.5, "between": 1.5,
	"next_trait": 2.0, "apart_trait": 3.0, "across_trait": 2.0, "alone": 2.0, "crowd": 1.5,
}

const BASIC_TAGS := ["window", "fire", "end"]
const PERSONALITY_BOOST := 3.0
## Wishes that mean "I want to be close to them".
const FRIENDLY := ["next", "across", "near", "same_side"]


## True if `who` avoids any trait the other guest has.
static func _dislikes(p: SeatingPuzzle, who: int, other: int) -> bool:
	var avoid: Dictionary = Cast.get_char(p.guests[who]["id"]).get("avoid_traits", {})
	for t in avoid:
		if p.guest_has_trait(other, t):
			return true
	return false


## Choose guests with "chemistry": someone who cares about a trait is more likely to
## share the table with a guest who has it (and the other way round).
static func _pick_cast(pool: Array, n: int, rng: RandomNumberGenerator) -> Array:
	var left := pool.duplicate()
	_shuffle(left, rng)
	var chosen := [left.pop_back()]
	while chosen.size() < n and not left.is_empty():
		var weights := []
		var total := 0.0
		for id in left:
			var w := 1.0 + 2.0 * _chemistry(id, chosen)
			weights.append(w)
			total += w
		var roll := rng.randf() * total
		var k := 0
		while k < weights.size() - 1 and roll > weights[k]:
			roll -= weights[k]
			k += 1
		chosen.append(left[k])
		left.remove_at(k)
	return chosen


static func _chemistry(id: String, others: Array) -> int:
	var me := Cast.get_char(id)
	var links := 0
	for o in others:
		var them := Cast.get_char(o)
		for key in ["avoid_traits", "seek_traits", "seek_across"]:
			for t in me.get(key, {}):
				if (them.get("traits", []) as Array).has(t):
					links += 1
			for t in them.get(key, {}):
				if (me.get("traits", []) as Array).has(t):
					links += 1
	return links


## Returns a level dictionary, or {} if this attempt failed (caller retries with another seed).
## opts: types (allowed wish types), max_solutions (1), max_per_guest (2), max_trials (3),
##       cast (ids to choose from), min_rules (0)
static func generate(spec: Dictionary, n_guests: int, rng: RandomNumberGenerator, opts := {}) -> Dictionary:
	var allowed: Array = opts.get("types", WEIGHTS.keys())
	var max_solutions: int = opts.get("max_solutions", 1)
	var max_per_guest: int = opts.get("max_per_guest", 2)
	var max_trials: int = opts.get("max_trials", 3)
	var pool: Array = opts.get("cast", Cast.ids()).duplicate()

	var p := SeatingPuzzle.new()
	p.build_layout(spec)
	if n_guests > p.seat_count() or n_guests > pool.size():
		return {}
	for id in _pick_cast(pool, n_guests, rng):
		p.add_guest(id)

	var seats := range(p.seat_count())
	_shuffle(seats, rng)
	var pos := PackedInt32Array()
	for i in n_guests:
		pos.append(seats[i])
	var occ := p.occupancy(pos)

	var candidates := _candidates(p, pos, occ, rng).filter(func(r): return allowed.has(r["type"]))
	var min_trait: int = opts.get("min_trait", 0)

	# A level can insist on a wish about one room feature (e.g. "plant"), so a feature that's
	# drawn also matters. A wish with a personal reason is preferred.
	var req_tag: String = opts.get("require_tag", "")
	if req_tag != "":
		var tag_cands := candidates.filter(func(r): return r["type"] in ["tag", "not_tag", "either"] and (r["tag"] == req_tag or r["tag2"] == req_tag))
		if tag_cands.is_empty():
			return {}
		var pick: Dictionary = tag_cands[rng.randi_range(0, tag_cands.size() - 1)]
		for r in tag_cands:
			if r.get("_p", false):
				pick = r
				break
		p.rules.append(pick)
		candidates.erase(pick)

	# Trait wishes ("won't sit next to anyone smelly") go in first, up to the level's quota,
	# at most one per guest so they are spread around the table.
	var trait_cands := candidates.filter(func(r): return SeatingPuzzle.TRAIT_RULES.has(r["type"]))
	_shuffle(trait_cands, rng)
	var owners_used := {}
	var traits_added := 0
	for r in trait_cands:
		if traits_added >= min_trait:
			break
		if owners_used.has(r["a"]):
			continue
		owners_used[r["a"]] = true
		p.rules.append(r)
		candidates.erase(r)
		traits_added += 1
	if traits_added < min_trait:
		return {}
	var protected := p.rules.duplicate()

	# Then the rest, personality wishes favored: they carry the character.
	var keyed := []
	for r in candidates:
		var w: float = WEIGHTS[r["type"]] * (PERSONALITY_BOOST if r.get("_p", false) else 1.0)
		keyed.append([pow(rng.randf(), 1.0 / w), r])
	keyed.sort_custom(func(x, y): return x[0] > y[0])

	var done := SeatingLogic.new(p).count_solutions([], max_solutions + 1) <= max_solutions
	for k in keyed:
		if done:
			break
		p.rules.append(k[1])
		if SeatingLogic.new(p).count_solutions([], max_solutions + 1) <= max_solutions:
			done = true
	if not done:
		return {}

	# Drop wishes that are not needed: generic ones first, so character-driven wishes
	# survive; the trait quota is never dropped.
	var generic := p.rules.filter(func(r): return not r.get("_p", false) and not protected.has(r))
	var personal := p.rules.filter(func(r): return r.get("_p", false) and not protected.has(r))
	_shuffle(generic, rng)
	_shuffle(personal, rng)
	for r in generic + personal:
		var i := p.rules.find(r)
		p.rules.remove_at(i)
		if SeatingLogic.new(p).count_solutions([], max_solutions + 1) > max_solutions:
			p.rules.insert(i, r)

	_balance_owners(p, max_per_guest)
	var per_guest := _owner_counts(p)
	for g in per_guest:
		if per_guest[g] > max_per_guest:
			return {}
	if p.rules.size() < opts.get("min_rules", 0):
		return {}

	var logic := SeatingLogic.new(p)
	var grade := logic.grade(max_trials)
	if not grade["ok"]:
		return {}
	var n_solutions := SeatingLogic.new(p).count_solutions([], 50)
	p.solution = pos
	var d := p.to_dict()
	d["stats"] = {"rules": p.rules.size(), "score": grade["score"], "trials": grade["trials"],
		"free": grade["free"], "solutions": n_solutions}
	return d


## Every wish that is TRUE for this seating and fits the guest's personality.
static func _candidates(p: SeatingPuzzle, pos: PackedInt32Array, occ: PackedInt32Array, rng: RandomNumberGenerator) -> Array:
	var out := []
	var n := p.guest_count()
	var tag_count := {}
	for tags in p.seat_tags:
		for t in tags:
			tag_count[t] = tag_count.get(t, 0) + 1
	var meaningful := func(tag: String) -> bool:
		return tag_count.get(tag, 0) > 0 and tag_count.get(tag, 0) < p.seat_count()

	for a in n:
		var who := Cast.get_char(p.guests[a]["id"])
		var sa := pos[a]
		var tags: PackedStringArray = p.seat_tags[sa]

		var likes: Dictionary = who.get("likes", {})
		var avoids: Dictionary = who.get("avoids", {})
		for tag in likes:
			if meaningful.call(tag) and tags.has(tag):
				out.append(_rule("tag", a, -1, -1, {"tag": tag, "why": likes[tag], "_p": true}))
		for tag in avoids:
			if meaningful.call(tag) and not tags.has(tag):
				out.append(_rule("not_tag", a, -1, -1, {"tag": tag, "why": avoids[tag], "_p": true}))
		var liked := likes.keys().filter(func(t): return meaningful.call(t))
		for i in liked.size():
			for j in range(i + 1, liked.size()):
				if tags.has(liked[i]) or tags.has(liked[j]):
					out.append(_rule("either", a, -1, -1, {"tag": liked[i], "tag2": liked[j], "why": likes[liked[i]], "_p": true}))
		# Plain seat wishes keep early levels simple even for guests without a matching personality.
		for tag in BASIC_TAGS:
			if meaningful.call(tag) and not likes.has(tag) and not avoids.has(tag):
				if tags.has(tag):
					out.append(_rule("tag", a, -1, -1, {"tag": tag}))
				elif tag != "end":
					out.append(_rule("not_tag", a, -1, -1, {"tag": tag}))

		var nb := PackedInt32Array()
		for s in p.neighbors[sa]:
			if occ[s] >= 0:
				nb.append(occ[s])
		var avoid_traits: Dictionary = who.get("avoid_traits", {})
		for t in avoid_traits:
			var members := p.trait_members(t, a)
			if members.is_empty():
				continue
			var clash := false
			for m in nb:
				if p.guest_has_trait(m, t):
					clash = true
			if not clash:
				out.append(_rule("apart_trait", a, -1, -1, {"trait": t, "why": avoid_traits[t], "_p": true}))
		var seek: Dictionary = who.get("seek_traits", {})
		for t in seek:
			for m in nb:
				if p.guest_has_trait(m, t):
					out.append(_rule("next_trait", a, -1, -1, {"trait": t, "why": seek[t], "_p": true}))
					break
		var seek_x: Dictionary = who.get("seek_across", {})
		for t in seek_x:
			var x := p.across[sa]
			if x >= 0 and occ[x] >= 0 and p.guest_has_trait(occ[x], t):
				out.append(_rule("across_trait", a, -1, -1, {"trait": t, "why": seek_x[t], "_p": true}))
		var social: Dictionary = who.get("social", {})
		if social.has("alone") and nb.is_empty() and p.neighbors[sa].size() > 0:
			out.append(_rule("alone", a, -1, -1, {"why": social["alone"], "_p": true}))
		if social.has("crowd") and nb.size() == 2:
			out.append(_rule("crowd", a, -1, -1, {"why": social["crowd"], "_p": true}))
		if nb.size() == 2 and p.neighbors[sa].size() == 2 and not (_dislikes(p, a, nb[0]) or _dislikes(p, a, nb[1])):
			out.append(_rule("between", a, nb[0], nb[1], {"why": _why("between", rng)}))

		for b in range(a + 1, n):
			var sb := pos[b]
			for type in SeatingPuzzle.PAIR:
				if p.rows == 1 and type in ["across", "not_across", "same_side", "other_side", "near"]:
					continue
				if p.pair_ok(type, sa, sb):
					var owner := a if rng.randf() < 0.5 else b
					var other := b if owner == a else a
					if FRIENDLY.has(type) and (_dislikes(p, owner, other) or _dislikes(p, other, owner)):
						continue   # no "wants to sit next to" someone they can't stand
					out.append(_rule(type, owner, other, -1, {"why": _why(type, rng)}))
	return out


static func _rule(type: String, a: int, b: int, c: int, extra := {}) -> Dictionary:
	var r := SeatingPuzzle.make_rule(type, a, b, str(extra.get("tag", "")))
	r["c"] = c
	r["tag2"] = str(extra.get("tag2", ""))
	r["trait"] = str(extra.get("trait", ""))
	r["why"] = str(extra.get("why", ""))
	r["_p"] = extra.get("_p", false)
	return r


## About half of the wishes about other guests get a playful reason.
static func _why(type: String, rng: RandomNumberGenerator) -> String:
	var options: Array = GENERIC_WHY.get(type, [])
	if options.is_empty() or rng.randf() < 0.5:
		return ""
	return options[rng.randi_range(0, options.size() - 1)]


## Wishes about another guest can be voiced by either one; spread them out.
static func _balance_owners(p: SeatingPuzzle, max_per_guest: int) -> void:
	for _pass in 3:
		var counts := _owner_counts(p)
		for r in p.rules:
			if not SeatingPuzzle.SYMMETRIC.has(r["type"]):
				continue
			var a: int = r["a"]
			var b: int = r["b"]
			if FRIENDLY.has(r["type"]) and _dislikes(p, b, a):
				continue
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


static func _shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
