class_name FibPuzzle
extends RefCounted
## "Who's fibbing?" (the Lobby). Something happened at the inn; each suspect, standing
## in a row, makes one statement. A known number of them are fibbing (always false);
## everyone else tells the truth. Find the culprit and the fibbers.
##
## Statement types (s["type"]), with s["by"] = speaker index:
##   did x / not x / either x,y      about who did it ("It was me!" when x == by)
##   trait t / not_trait t           about the culprit's trait
##   honest x / fibbing x            about another suspect's honesty
##   near / far                      culprit stands right next to the speaker (or not)
##   count n                         "Exactly n of us are fibbing."
## Level rules: liars = exact number of fibbers (-1 = unknown), culprit_lies = the culprit
## is one of the fibbers.

const INCIDENTS := {
	"cake": {"text": "Someone ate the last slice of cake!", "victim": "chef"},
	"mud": {"text": "Muddy footprints all over the lobby carpet!", "victim": ""},
	"bell": {"text": "Someone rang the front-desk bell at 3 a.m.!", "victim": ""},
	"vase": {"text": "The lobby vase is in pieces!", "victim": ""},
	"tiara": {"text": "The Duchess's tiara has gone missing!", "victim": "duchess"},
	"tea": {"text": "Someone put salt in Granny Purl's tea!", "victim": "granny"},
	"piano": {"text": "Someone played the lobby piano at midnight!", "victim": ""},
	"hat": {"text": "Bob's hard hat is full of jelly!", "victim": "bob"},
	"carrot": {"text": "Chilly's carrot nose ended up in the soup!", "victim": "chilly"},
	"portrait": {"text": "Someone drew a mustache on the lobby portrait!", "victim": ""},
	"feathers": {"text": "A pillow fight! Feathers all over the lobby!", "victim": ""},
	"cookies": {"text": "The cookie jar on the front desk is empty!", "victim": "chef"},
	"clock": {"text": "Someone turned the lobby clock back an hour!", "victim": ""},
	"socks": {"text": "A smelly sock was left on the front desk!", "victim": ""},
	"map": {"text": "Cap'n Barnacle's treasure map has a bite out of it!", "victim": "barnacle"},
	"yarn": {"text": "Granny Purl's yarn is tangled all over the lobby!", "victim": "granny"},
}

const CULPRIT_ONLY := ["did", "not", "either", "trait", "not_trait", "near", "far"]

var id := ""
var tip := ""
var incident := "cake"
var suspects: Array[String] = []     # cast ids, left to right
var liars := 1
var culprit_lies := false
var statements: Array[Dictionary] = []
var solution := {"culprit": 0, "liars": []}


static func from_dict(d: Dictionary) -> FibPuzzle:
	var p := FibPuzzle.new()
	p.id = str(d.get("id", ""))
	p.tip = str(d.get("tip", ""))
	p.incident = str(d.get("incident", "cake"))
	for s in d["suspects"]:
		p.suspects.append(str(s))
	p.liars = int(d.get("liars", 1))
	p.culprit_lies = bool(d.get("culprit_lies", false))
	for s in d["statements"]:
		p.statements.append(make(str(s["type"]), int(s["by"]), int(s.get("x", -1)), int(s.get("y", -1)), str(s.get("trait", "")), int(s.get("n", -1))))
	var sol: Dictionary = d.get("solution", {})
	p.solution = {"culprit": int(sol.get("culprit", 0)), "liars": Array(sol.get("liars", [])).map(func(v): return int(v))}
	return p


static func make(type: String, by: int, x := -1, y := -1, t := "", n := -1) -> Dictionary:
	return {"type": type, "by": by, "x": x, "y": y, "trait": t, "n": n}


func to_dict() -> Dictionary:
	var ss := []
	for s in statements:
		var o := {"type": s["type"], "by": s["by"]}
		for k in ["x", "y", "n"]:
			if s[k] >= 0:
				o[k] = s[k]
		if s["trait"] != "":
			o["trait"] = s["trait"]
		ss.append(o)
	var d := {"id": id, "incident": incident, "suspects": Array(suspects), "liars": liars,
		"culprit_lies": culprit_lies, "statements": ss, "solution": solution}
	if tip != "":
		d["tip"] = tip
	return d


func count() -> int:
	return suspects.size()


func has_trait(i: int, t: String) -> bool:
	return Cast.has_trait(suspects[i], t)


## Truth of a statement. honest[i]: 1 honest, 0 fibbing, -1 unknown.
## Returns 1 true, 0 false, -1 unknown (depends on someone's unknown honesty or no culprit yet).
func truth(s: Dictionary, culprit: int, honest: Array) -> int:
	var x: int = s["x"]
	if s["type"] in CULPRIT_ONLY and culprit < 0:
		return -1
	match s["type"]:
		"did": return int(culprit == x)
		"not": return int(culprit != x)
		"either": return int(culprit == x or culprit == s["y"])
		"trait": return int(has_trait(culprit, s["trait"]))
		"not_trait": return int(not has_trait(culprit, s["trait"]))
		"near": return int(absi(culprit - s["by"]) == 1)
		"far": return int(absi(culprit - s["by"]) != 1)
		"honest": return -1 if honest[x] < 0 else int(honest[x] == 1)
		"fibbing": return -1 if honest[x] < 0 else int(honest[x] == 0)
		"count":
			var n := 0
			for h in honest:
				if h < 0:
					return -1
				if h == 0:
					n += 1
			return int(n == s["n"])
	return -1


## Every (culprit, fibbers) that fits all statements and the level rules (stops at `limit`).
func solutions(limit := 1000) -> Array:
	var out := []
	var n := count()
	var masks := _masks()
	for c in n:
		for m in masks:
			var mask: int = m[0]
			if culprit_lies and not (mask & (1 << c)):
				continue
			if not _fits(c, m[1]):
				continue
			out.append({"culprit": c, "mask": mask})
			if out.size() >= limit:
				return out
	return out


## Honesty patterns allowed by the fibber count: [[mask, honest array]...], cached.
var _mask_cache := []
var _mask_cache_key := ""

func _masks() -> Array:
	var key := "%d/%d" % [count(), liars]
	if key == _mask_cache_key:
		return _mask_cache
	_mask_cache = []
	var n := count()
	for mask in 1 << n:
		var honest := []
		var k := 0
		for i in n:
			var fib := (mask & (1 << i)) != 0
			honest.append(0 if fib else 1)
			k += int(fib)
		if liars < 0 or k == liars:
			_mask_cache.append([mask, honest])
	_mask_cache_key = key
	return _mask_cache


func _fits(c: int, honest: Array) -> bool:
	for s in statements:
		if truth(s, c, honest) != honest[s["by"]]:
			return false
	return true


static func mask_of(liar_list: Array) -> int:
	var m := 0
	for i in liar_list:
		m |= 1 << int(i)
	return m


# --- Human-style reasoning (grading + hints) --------------------------------------

## Suppose `c` did it and reason forward like a person: statements whose truth is now
## known fix their speaker's honesty; "X is honest/fibbing" links two people; the fibber
## count fills in the rest. If stuck, try both options for someone ("what if").
## Returns {ok, steps, splits, why, who}: why = "count" | "conflict" | "culprit_honest" | "".
func reason(c: int, depth := 0) -> Dictionary:
	var n := count()
	var honest := []
	for i in n:
		honest.append(-1)
	return _reason(c, honest, depth)


func _reason(c: int, honest: Array, depth: int) -> Dictionary:
	var n := count()
	var steps := 0
	var changed := true
	while changed:
		changed = false
		for s in statements:
			var b: int = s["by"]
			var t := truth(s, c, honest)
			if t >= 0:
				if honest[b] < 0:
					honest[b] = t
					steps += 1
					changed = true
				elif honest[b] != t:
					return {"ok": false, "steps": steps + 1, "splits": 0, "why": "conflict", "who": b}
			elif honest[b] >= 0 and s["type"] in ["honest", "fibbing"] and honest[s["x"]] < 0:
				# Speaker's honesty known -> the person they talk about is known too.
				var says_honest: bool = (s["type"] == "honest") == (honest[b] == 1)
				honest[s["x"]] = 1 if says_honest else 0
				steps += 1
				changed = true
		# Fibber count.
		var fib := 0
		var unknown := 0
		for h in honest:
			if h == 0:
				fib += 1
			elif h < 0:
				unknown += 1
		if liars >= 0:
			if fib > liars or fib + unknown < liars:
				return {"ok": false, "steps": steps + 1, "splits": 0, "why": "count", "who": fib}
			if unknown > 0 and (fib == liars or fib + unknown == liars):
				var fill := 1 if fib == liars else 0
				for i in n:
					if honest[i] < 0:
						honest[i] = fill
				steps += 1
				changed = true
		if culprit_lies and honest[c] == 1:
			return {"ok": false, "steps": steps + 1, "splits": 0, "why": "culprit_honest", "who": c}
	# Anyone still unknown? Then a person has to try both options.
	for i in n:
		if honest[i] < 0:
			if depth >= 2:
				return {"ok": true, "steps": steps, "splits": 0, "why": "", "who": -1}
			var best := {}
			var splits := 1
			for v in [1, 0]:
				var h2 := honest.duplicate()
				h2[i] = v
				var r := _reason(c, h2, depth + 1)
				splits += r["splits"]
				steps += r["steps"]
				if r["ok"]:
					best = r
			if best.is_empty():
				return {"ok": false, "steps": steps, "splits": splits, "why": "conflict", "who": i}
			return {"ok": true, "steps": steps, "splits": splits, "why": "", "who": -1}
	return {"ok": true, "steps": steps, "splits": 0, "why": "", "who": -1}


## Difficulty: total reasoning effort over every suspect a player has to rule out.
func grade() -> Dictionary:
	var score := count() * 2
	var splits := 0
	for c in count():
		var r := reason(c)
		score += r["steps"] + 6 * r["splits"]
		splits += r["splits"]
	for s in statements:
		score += {"honest": 2, "fibbing": 2, "count": 3, "near": 1, "far": 1, "trait": 1, "not_trait": 1, "either": 1}.get(s["type"], 0)
	return {"score": score, "splits": splits}


# --- Text -------------------------------------------------------------------------

func rule_text() -> String:
	if culprit_lies and liars == 1:
		return "Only the culprit is fibbing. Everyone else tells the truth."
	if liars < 0:
		return "Nobody knows how many are fibbing."
	var who := "guest is" if liars == 1 else "guests are"
	var extra := " The culprit is one of them." if culprit_lies else ""
	return "Exactly %d %s fibbing; the rest tell the truth.%s" % [liars, who, extra]


## The statement in the speaker's words. name_fmt(i) decorates a suspect's name.
func statement_text(s: Dictionary, name_fmt := Callable(), trait_fmt := Callable()) -> String:
	var by: int = s["by"]
	var nm := func(i: int) -> String:
		if i == by:
			return "me"
		return name_fmt.call(i) if name_fmt.is_valid() else Cast.display_name(suspects[i])
	var t: String = s["trait"]
	if t != "" and trait_fmt.is_valid():
		t = trait_fmt.call(t)
	match s["type"]:
		"did": return "It was me!" if s["x"] == by else "It was %s." % nm.call(s["x"])
		"not": return "It wasn't me." if s["x"] == by else "It wasn't %s." % nm.call(s["x"])
		"either": return "It was %s or %s." % [nm.call(s["x"]), nm.call(s["y"])]
		"trait": return "Whoever did it is %s." % t
		"not_trait": return "Whoever did it isn't %s." % t
		"honest": return "%s is telling the truth." % nm.call(s["x"])
		"fibbing": return "%s is fibbing." % nm.call(s["x"])
		"near": return "The culprit is standing right next to me."
		"far": return "The culprit isn't standing next to me."
		"count": return "Exactly %d of us %s fibbing." % [s["n"], "is" if s["n"] == 1 else "are"]
	return "?"
