class_name SeatingLogic
extends RefCounted
## Human-style deduction over each guest's candidate seats ("domain").
##
## Techniques, easiest first (cost = how hard it feels to a player):
##   direct    a wish about the guest's own seat rules seats out (window, lamp...)
##   single    a guest with one seat left takes it away from everyone else
##   only_seat every guest must sit somewhere: a seat only one guest can use is theirs
##   pair      a wish linking two guests (next to, across...) rules seats out for both
##   group     wishes about traits, two neighbors, empty/full sides
##   what_if   "if X sat there, someone would have nowhere to go" (one level of trial)
##   free      several seatings work; any remaining choice is fine
##
## grade()           -> difficulty of a level (solved like a person would)
## count_solutions() -> propagation + branching; proves how many seatings work
## explain()         -> the next deduction from the current table, for hints

const COST := {"direct": 1, "single": 1, "only_seat": 2, "pair": 2, "group": 3, "what_if": 10, "free": 1}

var p: SeatingPuzzle
var tracing := false
var trace: Array = []     # {tech, rule, guest, after: PackedInt32Array}
var score := 0
var first_solution := PackedInt32Array()

var _scoring := true
var _unary: Array = []
var _pair: Array = []
var _group: Array = []
var _n := 0
var _m := 0
var _all_seats := PackedInt32Array()


func _init(puzzle: SeatingPuzzle) -> void:
	p = puzzle
	_n = p.seat_count()
	_m = p.guest_count()
	_all_seats = PackedInt32Array(range(_n))
	for i in p.rules.size():
		var t: String = p.rules[i]["type"]
		if SeatingPuzzle.UNARY.has(t):
			_unary.append(i)
		elif SeatingPuzzle.PAIR.has(t):
			_pair.append(i)
		else:
			_group.append(i)


## Candidate seats per guest; guests already placed (fixed[g] >= 0) have just that seat.
func domains(fixed := PackedInt32Array()) -> Array:
	var D := []
	for g in _m:
		if g < fixed.size() and fixed[g] >= 0:
			D.append(PackedInt32Array([fixed[g]]))
		else:
			D.append(_all_seats.duplicate())
	return D


static func copy(D: Array) -> Array:
	var out := []
	for d in D:
		out.append((d as PackedInt32Array).duplicate())
	return out


# --- Propagation --------------------------------------------------------------

## Apply deductions until nothing changes. Returns -1 on contradiction, else 1.
func propagate(D: Array) -> int:
	while true:
		var r := _step(D)
		if r < 0:
			return -1
		if r == 0:
			return 1
	return 1


func _step(D: Array) -> int:
	for tech in ["direct", "single", "only_seat", "pair", "group"]:
		var r: int = call("_t_" + tech, D)
		if r != 0:
			if r > 0 and _scoring:
				score += COST[tech]
			return r
	return 0


func _restrict(D: Array, g: int, keep: PackedInt32Array, tech: String, rule: int) -> int:
	if keep.size() == (D[g] as PackedInt32Array).size():
		return 0
	D[g] = keep
	if tracing:
		trace.append({"tech": tech, "rule": rule, "guest": g, "after": keep.duplicate()})
	return -1 if keep.is_empty() else 1


func _t_direct(D: Array) -> int:
	for i in _unary:
		var r: Dictionary = p.rules[i]
		var a: int = r["a"]
		var keep := PackedInt32Array()
		for s in D[a]:
			if p.unary_ok(r, s):
				keep.append(s)
		var res := _restrict(D, a, keep, "direct", i)
		if res != 0:
			return res
	# Structural parts of other wishes: "between"/"crowd" need two side seats, "across" needs a facing seat.
	for i in _group:
		var r: Dictionary = p.rules[i]
		var a: int = r["a"]
		var keep := PackedInt32Array()
		for s in D[a]:
			var ok := true
			match r["type"]:
				"between", "crowd":
					ok = p.neighbors[s].size() == 2
				"across_trait":
					ok = p.across[s] >= 0
				"alone":
					ok = _m < _n or p.neighbors[s].is_empty()   # a full table leaves no empty side seats
			if ok:
				keep.append(s)
		var res := _restrict(D, a, keep, "direct", i)
		if res != 0:
			return res
	return 0


func _t_single(D: Array) -> int:
	for g in _m:
		if (D[g] as PackedInt32Array).size() != 1:
			continue
		var s: int = D[g][0]
		for h in _m:
			if h != g and (D[h] as PackedInt32Array).has(s):
				var keep := (D[h] as PackedInt32Array).duplicate()
				keep.remove_at(keep.find(s))
				return _restrict(D, h, keep, "single", -1)
	return 0


func _t_only_seat(D: Array) -> int:
	if _m != _n:
		return 0
	for s in _n:
		var holder := -1
		var count := 0
		for g in _m:
			if (D[g] as PackedInt32Array).has(s):
				holder = g
				count += 1
		if count == 0:
			return -1
		if count == 1 and (D[holder] as PackedInt32Array).size() > 1:
			return _restrict(D, holder, PackedInt32Array([s]), "only_seat", -1)
	return 0


func _t_pair(D: Array) -> int:
	for i in _pair:
		var r: Dictionary = p.rules[i]
		var type: String = r["type"]
		var a: int = r["a"]
		var b: int = r["b"]
		var keep_a := PackedInt32Array()
		var keep_b := PackedInt32Array()
		for s in D[a]:
			for t in D[b]:
				if s != t and p.pair_ok(type, s, t):
					keep_a.append(s)
					break
		for t in D[b]:
			for s in D[a]:
				if s != t and p.pair_ok(type, s, t):
					keep_b.append(t)
					break
		var ra := _restrict(D, a, keep_a, "pair", i)
		if ra < 0:
			return -1
		var rb := _restrict(D, b, keep_b, "pair", i)
		if rb < 0:
			return -1
		if ra > 0 or rb > 0:
			return 1
	return 0


func _t_group(D: Array) -> int:
	for i in _group:
		var r: Dictionary = p.rules[i]
		var res := 0
		match r["type"]:
			"between": res = _g_between(D, i, r)
			"apart_trait": res = _g_apart_trait(D, i, r)
			"next_trait": res = _g_next_trait(D, i, r)
			"across_trait": res = _g_across_trait(D, i, r)
			"alone": res = _g_alone(D, i, r)
			"crowd": res = _g_crowd(D, i, r)
		if res != 0:
			return res
	return 0


func _g_between(D: Array, i: int, r: Dictionary) -> int:
	var a: int = r["a"]
	var b: int = r["b"]
	var c: int = r["c"]
	var ka := PackedInt32Array()
	var kb := {}
	var kc := {}
	for s in D[a]:
		var nb: PackedInt32Array = p.neighbors[s]
		if nb.size() != 2:
			continue
		var ok := false
		for k in 2:
			var tb := nb[k]
			var tc := nb[1 - k]
			if (D[b] as PackedInt32Array).has(tb) and (D[c] as PackedInt32Array).has(tc):
				ok = true
				kb[tb] = true
				kc[tc] = true
		if ok:
			ka.append(s)
	var res := _restrict(D, a, ka, "group", i)
	if res < 0:
		return -1
	var rb := _restrict(D, b, _filter(D[b], kb), "group", i)
	if rb < 0:
		return -1
	var rc := _restrict(D, c, _filter(D[c], kc), "group", i)
	if rc < 0:
		return -1
	return 1 if res > 0 or rb > 0 or rc > 0 else 0


func _g_apart_trait(D: Array, i: int, r: Dictionary) -> int:
	var a: int = r["a"]
	var members := p.trait_members(r["trait"], a)
	# a can't take a seat if some member is forced to sit beside it.
	var ka := PackedInt32Array()
	for s in D[a]:
		var ok := true
		for m in members:
			if _subset_of(D[m], p.neighbors[s]):
				ok = false
				break
		if ok:
			ka.append(s)
	var res := _restrict(D, a, ka, "group", i)
	if res != 0:
		return res
	# A member can't take a seat that is beside every seat a could still use.
	for m in members:
		var km := PackedInt32Array()
		for t in D[m]:
			var blocked := true
			for s in D[a]:
				if s != t and not p.neighbors[s].has(t):
					blocked = false
					break
			if not blocked:
				km.append(t)
		res = _restrict(D, m, km, "group", i)
		if res != 0:
			return res
	return 0


func _g_next_trait(D: Array, i: int, r: Dictionary) -> int:
	var a: int = r["a"]
	var members := p.trait_members(r["trait"], a)
	var ka := PackedInt32Array()
	for s in D[a]:
		if _someone_can_reach(D, members, p.neighbors[s], s):
			ka.append(s)
	var res := _restrict(D, a, ka, "group", i)
	if res != 0:
		return res
	return _only_helper(D, i, a, members, func(s): return p.neighbors[s])


func _g_across_trait(D: Array, i: int, r: Dictionary) -> int:
	var a: int = r["a"]
	var members := p.trait_members(r["trait"], a)
	var ka := PackedInt32Array()
	for s in D[a]:
		if p.across[s] >= 0 and _someone_can_reach(D, members, PackedInt32Array([p.across[s]]), s):
			ka.append(s)
	var res := _restrict(D, a, ka, "group", i)
	if res != 0:
		return res
	return _only_helper(D, i, a, members, func(s): return PackedInt32Array([p.across[s]]) if p.across[s] >= 0 else PackedInt32Array())


## When a's seat is fixed and only one member can fill the needed spot, that member must go there.
func _only_helper(D: Array, i: int, a: int, members: PackedInt32Array, spots_of: Callable) -> int:
	if (D[a] as PackedInt32Array).size() != 1:
		return 0
	var spots: PackedInt32Array = spots_of.call(D[a][0])
	var helper := -1
	for m in members:
		for t in D[m]:
			if spots.has(t):
				if helper >= 0 and helper != m:
					return 0
				helper = m
	if helper < 0:
		return 0
	var keep := PackedInt32Array()
	for t in D[helper]:
		if spots.has(t):
			keep.append(t)
	return _restrict(D, helper, keep, "group", i)


func _g_alone(D: Array, i: int, r: Dictionary) -> int:
	var a: int = r["a"]
	var ka := PackedInt32Array()
	for s in D[a]:
		var ok := true
		for h in _m:
			if h != a and _subset_of(D[h], p.neighbors[s]):
				ok = false
				break
		if ok:
			ka.append(s)
	var res := _restrict(D, a, ka, "group", i)
	if res != 0:
		return res
	if (D[a] as PackedInt32Array).size() == 1:
		var side: PackedInt32Array = p.neighbors[D[a][0]]
		for h in _m:
			if h == a:
				continue
			var kh := PackedInt32Array()
			for t in D[h]:
				if not side.has(t):
					kh.append(t)
			res = _restrict(D, h, kh, "group", i)
			if res != 0:
				return res
	return 0


func _g_crowd(D: Array, i: int, r: Dictionary) -> int:
	var a: int = r["a"]
	var ka := PackedInt32Array()
	for s in D[a]:
		var ok := true
		for t in p.neighbors[s]:
			var any := false
			for h in _m:
				if h != a and (D[h] as PackedInt32Array).has(t):
					any = true
					break
			if not any:
				ok = false
				break
		if ok:
			ka.append(s)
	var res := _restrict(D, a, ka, "group", i)
	if res != 0:
		return res
	if (D[a] as PackedInt32Array).size() == 1:
		for t in p.neighbors[D[a][0]]:
			var only := -1
			var count := 0
			for h in _m:
				if h != a and (D[h] as PackedInt32Array).has(t):
					only = h
					count += 1
			if count == 1 and (D[only] as PackedInt32Array).size() > 1:
				return _restrict(D, only, PackedInt32Array([t]), "group", i)
	return 0


func _someone_can_reach(D: Array, members: PackedInt32Array, spots: PackedInt32Array, own: int) -> bool:
	for m in members:
		for t in D[m]:
			if t != own and spots.has(t):
				return true
	return false


static func _subset_of(d: PackedInt32Array, of: PackedInt32Array) -> bool:
	for x in d:
		if not of.has(x):
			return false
	return true


static func _filter(d: PackedInt32Array, allowed: Dictionary) -> PackedInt32Array:
	var out := PackedInt32Array()
	for x in d:
		if allowed.has(x):
			out.append(x)
	return out


# --- Search -------------------------------------------------------------------

func _smallest(D: Array) -> int:
	var best := -1
	var best_n := 1 << 30
	for g in _m:
		var n := (D[g] as PackedInt32Array).size()
		if n > 1 and n < best_n:
			best = g
			best_n = n
	return best


static func _assignment(D: Array) -> PackedInt32Array:
	var pos := PackedInt32Array()
	for d in D:
		pos.append(d[0])
	return pos


## Number of seatings that make everyone happy (stops at `limit`). Fills first_solution.
func count_solutions(D: Array = [], limit := 2) -> int:
	return solutions(D, limit).size()


## Up to `limit` distinct seatings that make everyone happy.
func solutions(D: Array = [], limit := 2) -> Array:
	if D.is_empty():
		D = domains()
	var saved := [_scoring, tracing]
	_scoring = false
	tracing = false
	var found := []
	_search(copy(D), limit, found)
	_scoring = saved[0]
	tracing = saved[1]
	first_solution = found[0] if not found.is_empty() else PackedInt32Array()
	return found


func _search(D: Array, limit: int, found: Array) -> void:
	if found.size() >= limit or propagate(D) < 0:
		return
	var g := _smallest(D)
	if g < 0:
		var pos := _assignment(D)
		if p.is_solved(pos):
			found.append(pos)
		return
	for s in D[g]:
		var D2 := copy(D)
		D2[g] = PackedInt32Array([s])
		_search(D2, limit, found)
		if found.size() >= limit:
			return


# --- Grading -------------------------------------------------------------------

## Solve like a player. ok=false if it needs more than `max_trials` what-ifs or
## hides a trap (a choice that looks free but dead-ends).
func grade(max_trials := 3) -> Dictionary:
	score = 0
	_scoring = true
	var trials := 0
	var free := 0
	var D := domains()
	if propagate(D) < 0:
		return {"ok": false, "why": "contradiction"}
	while _smallest(D) >= 0:
		var ruled := _find_what_if(D)
		if not ruled.is_empty():
			trials += 1
			score += COST["what_if"]
			if trials > max_trials:
				return {"ok": false, "why": "too many what-ifs", "score": score, "trials": trials}
			var g: int = ruled[0]
			var keep := (D[g] as PackedInt32Array).duplicate()
			keep.remove_at(keep.find(ruled[1]))
			D[g] = keep
			if propagate(D) < 0:
				return {"ok": false, "why": "contradiction"}
			continue
		var fg := _smallest(D)
		for s in D[fg]:
			var D2 := copy(D)
			D2[fg] = PackedInt32Array([s])
			if count_solutions(D2, 1) == 0:
				return {"ok": false, "why": "trap"}
		D[fg] = PackedInt32Array([D[fg][0]])
		free += 1
		score += COST["free"]
		_scoring = true
		if propagate(D) < 0:
			return {"ok": false, "why": "contradiction"}
	return {"ok": true, "score": score, "trials": trials, "free": free}


## A (guest, seat) that leads straight to a contradiction, trying the guests with
## the fewest options first (that is where a person would look). [] if none.
func _find_what_if(D: Array) -> Array:
	var order := []
	for g in _m:
		if (D[g] as PackedInt32Array).size() > 1:
			order.append(g)
	order.sort_custom(func(x, y): return (D[x] as PackedInt32Array).size() < (D[y] as PackedInt32Array).size())
	var saved := [_scoring, tracing]
	_scoring = false
	tracing = false
	var result := []
	for g in order:
		for s in D[g]:
			var D2 := copy(D)
			D2[g] = PackedInt32Array([s])
			if propagate(D2) < 0:
				result = [g, s]
				break
		if not result.is_empty():
			break
	_scoring = saved[0]
	tracing = saved[1]
	return result


# --- Hints -----------------------------------------------------------------------

## The next deduction from a (consistent) partial seating.
## Returns {kind, guest, rules: [rule indices], tech, key: rule of the final step (-1 if none),
## seats: candidate seats to show, seat: answer}
## kind: "deduce" (logic pins a waiting guest down), "what_if", "free", or "done".
func explain(pos: PackedInt32Array) -> Dictionary:
	var D := domains(pos)
	var sols := solutions(D, 1)
	var answer: PackedInt32Array = sols[0] if not sols.is_empty() else PackedInt32Array()
	tracing = true
	trace = []
	_scoring = false
	var r := propagate(D)
	tracing = false
	if r < 0 or answer.is_empty():
		return {"kind": "stuck"}

	# First waiting guest that logic alone pins to one seat.
	for k in trace.size():
		var step: Dictionary = trace[k]
		var g: int = step["guest"]
		if pos[g] >= 0 or (step["after"] as PackedInt32Array).size() != 1:
			continue
		# Rules that narrowed this guest, and the last few seats still open before the final step.
		var rule_ids := []
		var before := _all_seats_free(pos)
		for j in k + 1:
			var st: Dictionary = trace[j]
			if st["guest"] != g:
				continue
			if st["rule"] >= 0 and not rule_ids.has(st["rule"]):
				rule_ids.append(st["rule"])
			if j < k and (st["after"] as PackedInt32Array).size() > 1:
				before = st["after"]
		return {"kind": "deduce", "guest": g, "rules": rule_ids, "tech": step["tech"],
			"key": step["rule"], "seats": before, "seat": answer[g]}

	# Logic stalls: a what-if is needed, or the remaining choice is free.
	var ruled := _find_what_if(D)
	if not ruled.is_empty():
		var g: int = ruled[0]
		return {"kind": "what_if", "guest": g, "rules": [], "tech": "what_if",
			"seats": D[g], "seat": answer[g], "bad_seat": ruled[1]}
	var fg := _smallest(D)
	if fg < 0:
		for g in _m:
			if pos[g] < 0:
				return {"kind": "deduce", "guest": g, "rules": [], "tech": "single", "seats": D[g], "seat": answer[g]}
		return {"kind": "done"}
	return {"kind": "free", "guest": fg, "rules": [], "tech": "free", "seats": D[fg], "seat": answer[fg]}


func _all_seats_free(pos: PackedInt32Array) -> PackedInt32Array:
	var occ := p.occupancy(pos)
	var out := PackedInt32Array()
	for s in _n:
		if occ[s] < 0:
			out.append(s)
	return out
