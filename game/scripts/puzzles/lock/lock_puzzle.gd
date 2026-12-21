class_name LockPuzzle
extends RefCounted
## "Crack the code" (the Safe). A guest forgot their lock code; clues narrow it down.
## Codes use different digits (0-9 allowed anywhere).
##
## Clue types (c["type"]):
##   guess   g=[digits], right, close   right = correct digit in the right place,
##                                      close = correct digit in the wrong place
##   sum n                              digits add up to n
##   even n                             exactly n digits are even
##   rising / falling                   digits go up / down left to right
##   bigger a, b                        digit a is bigger than digit b (positions)
##   double a, b                        digit a is double digit b
##   odd i / even_at i                  the digit at i is odd / even
##   has d / lacks d                    the code contains / doesn't contain d

const OWNERS := {
	"granny": "Granny Purl forgot the code to her suitcase!",
	"barnacle": "Cap'n Barnacle can't open his treasure chest!",
	"smokey": "Smokey's cigar box is locked tight!",
	"chef": "Chef Gusto locked the secret spice cabinet!",
	"count": "Count Fangsworth's coffin has a combination lock!",
	"bob": "Bob's toolbox is stuck shut!",
	"duchess": "The Duchess's jewelry box won't open!",
	"dj": "DJ Wub locked his record case!",
	"hunch": "Inspector Hunch locked his case files... and forgot how!",
	"whiskers": "Someone locked Whiskers' treat jar!",
}

const POS_NAMES := ["first", "second", "third", "fourth", "fifth"]

var id := ""
var tip := ""
var owner := "granny"
var digits := 3
var clues: Array[Dictionary] = []
var solution := PackedInt32Array()


static func from_dict(d: Dictionary) -> LockPuzzle:
	var p := LockPuzzle.new()
	p.id = str(d.get("id", ""))
	p.tip = str(d.get("tip", ""))
	p.owner = str(d.get("owner", "granny"))
	p.digits = int(d.get("digits", 3))
	for c in d["clues"]:
		var clue := {}
		for k in c:
			clue[k] = c[k]
		clue["type"] = str(c["type"])
		for k in ["n", "a", "b", "i", "d", "right", "close"]:
			if clue.has(k):
				clue[k] = int(clue[k])
		if clue.has("g"):
			clue["g"] = PackedInt32Array(Array(clue["g"]).map(func(v): return int(v)))
		p.clues.append(clue)
	p.solution = PackedInt32Array(Array(d.get("solution", [])).map(func(v): return int(v)))
	return p


func to_dict() -> Dictionary:
	var cs := []
	for c in clues:
		var o := c.duplicate()
		if o.has("g"):
			o["g"] = Array(o["g"])
		cs.append(o)
	var d := {"id": id, "owner": owner, "digits": digits, "clues": cs, "solution": Array(solution)}
	if tip != "":
		d["tip"] = tip
	return d


## Does `code` satisfy clue c?
static func check(c: Dictionary, code: PackedInt32Array) -> bool:
	match c["type"]:
		"guess":
			var fb := feedback(c["g"], code)
			return fb.x == c["right"] and fb.y == c["close"]
		"sum":
			var s := 0
			for v in code:
				s += v
			return s == c["n"]
		"even":
			var k := 0
			for v in code:
				if v % 2 == 0:
					k += 1
			return k == c["n"]
		"rising", "falling":
			for i in code.size() - 1:
				if (code[i + 1] <= code[i]) if c["type"] == "rising" else (code[i + 1] >= code[i]):
					return false
			return true
		"bigger":
			return code[c["a"]] > code[c["b"]]
		"double":
			return code[c["a"]] == 2 * code[c["b"]]
		"odd":
			return code[c["i"]] % 2 == 1
		"even_at":
			return code[c["i"]] % 2 == 0
		"has":
			return code.has(c["d"])
		"lacks":
			return not code.has(c["d"])
	return false


## (right place, wrong place) of guess g against code.
static func feedback(g: PackedInt32Array, code: PackedInt32Array) -> Vector2i:
	var right := 0
	var common := 0
	for i in g.size():
		if g[i] == code[i]:
			right += 1
		if code.has(g[i]):
			common += 1
	return Vector2i(right, common - right)


func satisfies(code: PackedInt32Array) -> bool:
	for c in clues:
		if not check(c, code):
			return false
	return true


## Every code with different digits (cached per length).
static var _all_codes := {}

static func all_codes(n: int) -> Array:
	if _all_codes.has(n):
		return _all_codes[n]
	var out := []
	var cur := PackedInt32Array()
	_build(n, cur, out)
	_all_codes[n] = out
	return out


static func _build(n: int, cur: PackedInt32Array, out: Array) -> void:
	if cur.size() == n:
		out.append(cur.duplicate())
		return
	for d in 10:
		if not cur.has(d):
			cur.append(d)
			_build(n, cur, out)
			cur.remove_at(cur.size() - 1)


func solutions(limit := 100000) -> Array:
	var out := []
	for code in all_codes(digits):
		if satisfies(code):
			out.append(code)
			if out.size() >= limit:
				break
	return out


# --- Text -------------------------------------------------------------------------

func title() -> String:
	return OWNERS.get(owner, "This lock needs a code!")


func _pos(i: int) -> String:
	return "last" if i == digits - 1 else POS_NAMES[i]


## "One number" / "Two numbers" / "All three numbers".
func _count_numbers(n: int) -> String:
	if n == digits:
		return "All %s numbers" % _num(n)
	return "%s number%s" % [_num(n).capitalize(), "" if n == 1 else "s"]


static func _num(n: int) -> String:
	return ["no", "one", "two", "three", "four", "five"][n] if n < 6 else str(n)


## The clue as a sentence (for guess clues, the sentence that goes under the digits).
func clue_text(c: Dictionary) -> String:
	match c["type"]:
		"guess":
			var r: int = c["right"]
			var w: int = c["close"]
			if r == 0 and w == 0:
				return "Nothing is right."
			if w == 0:
				return "%s %s right and in the right place." % [_count_numbers(r), "is" if r == 1 else "are"]
			if r == 0:
				return "%s %s right but in the wrong place%s." % [_count_numbers(w), "is" if w == 1 else "are", "" if w == 1 else "s"]
			return "%s in the right place; %s right but in the wrong place%s." % [
				_count_numbers(r), _num(w) + (" is" if w == 1 else " are"), "" if w == 1 else "s"]
		"sum": return "The digits add up to %d." % c["n"]
		"even":
			if c["n"] == 0:
				return "None of the digits are even."
			return "Exactly %s of the digits %s even." % [_num(c["n"]), "is" if c["n"] == 1 else "are"]
		"rising": return "The digits go up from left to right."
		"falling": return "The digits go down from left to right."
		"bigger": return "The %s digit is bigger than the %s." % [_pos(c["a"]), _pos(c["b"])]
		"double": return "The %s digit is double the %s." % [_pos(c["a"]), _pos(c["b"])]
		"odd": return "The %s digit is odd." % _pos(c["i"])
		"even_at": return "The %s digit is even." % _pos(c["i"])
		"has": return "There's a %d somewhere in the code." % c["d"]
		"lacks": return "There's no %d in the code." % c["d"]
	return "?"


# --- Difficulty & hints ----------------------------------------------------------------

## Digits a person can rule out or in by reading one clue at a time, without chaining clues:
## nothing-right guesses, has/lacks, "none of the digits are even", guesses where every digit
## counts. Hint 2 marks these; it must not hand over the code (QA: the old version circled
## exactly the code's digits).
func direct_facts() -> Dictionary:
	var never := {}
	var always := {}
	for c in clues:
		match c["type"]:
			"lacks":
				never[c["d"]] = true
			"has":
				always[c["d"]] = true
			"guess":
				var hits: int = c["right"] + c["close"]
				for v in c["g"]:
					if hits == 0:
						never[v] = true
					elif hits == digits:
						always[v] = true
			"even":
				for v in 10:
					if (c["n"] == 0 and v % 2 == 0) or (c["n"] == digits and v % 2 == 1):
						never[v] = true
	var nv := never.keys()
	var al := always.keys()
	nv.sort()
	al.sort()
	return {"never": nv, "always": al}


## The first guess clue that the known digits settle: the rest of its digits are now all in
## the code or all out. -1 if there is none.
func next_clue(never: Array, always: Array) -> int:
	for i in clues.size():
		var c: Dictionary = clues[i]
		if c["type"] != "guess":
			continue
		var hits: int = c["right"] + c["close"]
		var yes := 0
		var unknown := 0
		for v in c["g"]:
			if always.has(v):
				yes += 1
			elif not never.has(v):
				unknown += 1
		if unknown > 0 and (yes == hits or yes + unknown == hits):
			return i
	return -1


## The first clue about the numbers themselves (sum, order, odd/even...) that single-clue
## reading doesn't use up. -1 if none.
func number_clue() -> int:
	for i in clues.size():
		var c: Dictionary = clues[i]
		match c["type"]:
			"sum", "rising", "falling", "bigger", "double", "odd", "even_at":
				return i
			"even":
				if c["n"] != 0 and c["n"] != digits:
					return i
	return -1


## The two guess clues (not "nothing is right") that share the most digits not yet ruled out:
## [i, j, [digits]], or [] if none share any.
func shared_clues(never := []) -> Array:
	var best := []
	var useful := func(c: Dictionary) -> bool: return c["type"] == "guess" and c["right"] + c["close"] > 0
	for i in clues.size():
		for j in range(i + 1, clues.size()):
			if not useful.call(clues[i]) or not useful.call(clues[j]):
				continue
			var common := []
			for v in clues[i]["g"]:
				if (clues[j]["g"] as PackedInt32Array).has(v) and not never.has(v):
					common.append(v)
			if common.size() > (0 if best.is_empty() else (best[2] as Array).size()):
				best = [i, j, common]
	return best


## Difficulty: narrow the code down like a person would - always use the clue that
## rules out the most next - and add up how many codes are still possible after each
## step (in bits). Many codes left for many steps = a harder lock.
func grade() -> Dictionary:
	var left := all_codes(digits)
	var unused := clues.duplicate()
	var bits := 0.0
	while not unused.is_empty() and left.size() > 1:
		var best_i := 0
		var best_left := []
		for i in unused.size():
			var kept := left.filter(func(code): return check(unused[i], code))
			if i == 0 or kept.size() < best_left.size():
				best_i = i
				best_left = kept
		unused.remove_at(best_i)
		left = best_left
		bits += log(maxf(left.size(), 1)) / log(2.0)
	var score := int(round(bits * 3.0)) + clues.size() * 2
	for c in clues:
		if c["type"] == "guess" and c["right"] > 0 and c["close"] > 0:
			score += 3
	return {"score": score}
