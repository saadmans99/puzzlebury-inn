class_name PatternPuzzle
extends RefCounted
## "What comes next?" sequences for the Library.
##   kind "numbers": a number sequence from a rule family, one term hidden.
##   kind "shapes":  symbols whose attributes (shape, color, turn, dots) each follow a rule.
## Multiple choice: 4 options, exactly one fits. Distractors are checked so none of them
## also fits a simple rule.

const FAMILIES := ["add", "multiply", "grow", "alternate", "squares", "fib", "add_mul", "double_gap"]
const SHAPES := ["circle", "square", "triangle", "star", "heart", "diamond"]
# Checked for red-green colour blindness (worst pair deltaE 24 simulated, was 12).
const COLORS := ["#e8716a", "#9ae0c0", "#8ec5f0", "#f6c85f", "#a070d0"]

var id := ""
var tip := ""
var kind := "numbers"
var family := ""
var terms: Array = []          # numbers, or shape dicts {shape, color, turn, dots}
var blank := 0                 # index of the hidden term
var options: Array = []        # 4 candidates for the blank (same type as terms)
var answer := 0                # index into options
var explain := ""              # the rule in words (hints)


static func from_dict(d: Dictionary) -> PatternPuzzle:
	var p := PatternPuzzle.new()
	p.id = str(d.get("id", ""))
	p.tip = str(d.get("tip", ""))
	p.kind = str(d["kind"])
	p.family = str(d.get("family", ""))
	p.terms = _norm(d["terms"], p.kind)
	p.blank = int(d["blank"])
	p.options = _norm(d["options"], p.kind)
	p.answer = int(d["answer"])
	p.explain = str(d.get("explain", ""))
	return p


static func _norm(arr: Array, k: String) -> Array:
	if k == "numbers":
		return arr.map(func(v): return int(v))
	return arr.map(func(v): return {"shape": str(v["shape"]), "color": str(v["color"]), "turn": int(v["turn"]), "dots": int(v["dots"])})


func to_dict() -> Dictionary:
	var d := {"id": id, "kind": kind, "family": family, "terms": terms, "blank": blank,
		"options": options, "answer": answer, "explain": explain}
	if tip != "":
		d["tip"] = tip
	return d


func correct() -> Variant:
	return terms[blank]


# --- Numbers -----------------------------------------------------------------------

## A number sequence of length n for a family; params chosen by rng. Returns [terms, explanation].
static func make_numbers(fam: String, n: int, rng: RandomNumberGenerator) -> Array:
	var t := []
	var why := ""
	match fam:
		"add":
			var a := rng.randi_range(1, 20)
			var d := rng.randi_range(2, 9)
			for i in n:
				t.append(a + d * i)
			why = "Each number is %d more than the one before." % d
		"multiply":
			var a := rng.randi_range(1, 5)
			var r := rng.randi_range(2, 3)
			for i in n:
				t.append(a * int(pow(r, i)))
			why = "Each number is %s the one before." % ("double" if r == 2 else "three times")
		"grow":
			var a := rng.randi_range(1, 10)
			var d := rng.randi_range(1, 3)
			var v := a
			for i in n:
				t.append(v)
				v += d + i
			why = "The jumps grow by one each time (+%d, +%d, +%d...)." % [d, d + 1, d + 2]
		"alternate":
			var a := rng.randi_range(1, 9)
			var b := rng.randi_range(20, 40)
			var da := rng.randi_range(2, 5)
			var db := -rng.randi_range(1, 4)
			for i in n:
				t.append(a + da * (i / 2) if i % 2 == 0 else b + db * (i / 2))
			why = "Two patterns take turns: every other number goes up by %d, the others go down by %d." % [da, -db]
		"squares":
			var o := rng.randi_range(0, 3)
			var s := rng.randi_range(1, 3)
			for i in n:
				t.append((s + i) * (s + i) + o)
			why = "They are square numbers%s (%d, %d, %d...)." % ["" if o == 0 else " plus %d" % o, s * s, (s + 1) * (s + 1), (s + 2) * (s + 2)]
		"fib":
			var a := rng.randi_range(1, 4)
			var b := rng.randi_range(a, a + 4)
			t.append(a)
			t.append(b)
			for i in range(2, n):
				t.append(t[i - 1] + t[i - 2])
			why = "Each number is the two before it added together."
		"add_mul":
			var v := rng.randi_range(1, 4)
			var add := rng.randi_range(1, 4)
			var mul := 2
			for i in n:
				t.append(v)
				v = v + add if i % 2 == 0 else v * mul
			why = "It takes turns: add %d, then double, add %d, then double..." % [add, add]
		"double_gap":
			var v := rng.randi_range(1, 10)
			var g := rng.randi_range(1, 3)
			for i in n:
				t.append(v)
				v += g
				g *= 2
			why = "The jumps double each time."
	return [t, why]


## Does a complete number sequence follow family `fam` (for some parameters)?
static func fits_numbers(fam: String, s: Array) -> bool:
	var n := s.size()
	if n < 4:
		return false
	match fam:
		"add":
			for i in range(2, n):
				if s[i] - s[i - 1] != s[1] - s[0]:
					return false
			return true
		"multiply":
			if s[0] == 0 or s[1] % s[0] != 0:
				return false
			var r: int = s[1] / s[0]
			for i in range(2, n):
				if s[i] != s[i - 1] * r:
					return false
			return r > 1
		"grow":
			for i in range(2, n):
				if (s[i] - s[i - 1]) - (s[i - 1] - s[i - 2]) != 1:
					return false
			return true
		"alternate":
			for i in range(2, n):
				if s[i] - s[i - 2] != (s[2] - s[0] if i % 2 == 0 else s[3] - s[1]):
					return false
			return true
		"squares":
			var o: int = s[0] - int(round(sqrt(maxf(s[0], 0.0)))) ** 2
			for off in range(0, 4):
				var ok := true
				var base := int(round(sqrt(maxf(s[0] - off, 0.0))))
				for i in n:
					if s[i] != (base + i) * (base + i) + off:
						ok = false
						break
				if ok:
					return true
			return false
		"fib":
			for i in range(2, n):
				if s[i] != s[i - 1] + s[i - 2]:
					return false
			return true
		"add_mul":
			var add: int = s[1] - s[0]
			for i in range(1, n):
				var expect: int = s[i - 1] + add if (i - 1) % 2 == 0 else s[i - 1] * 2
				if s[i] != expect:
					return false
			return true
		"double_gap":
			for i in range(2, n):
				if s[i] - s[i - 1] != 2 * (s[i - 1] - s[i - 2]):
					return false
			return true
	return false


static func fits_any_number_rule(s: Array) -> bool:
	for f in FAMILIES:
		if fits_numbers(f, s):
			return true
	return false


# --- Shapes ------------------------------------------------------------------------

## rules: {attr: ["const"|"cycle"|"step", period/step]} for attr in shape, color, turn, dots.
static func shape_at(rules: Dictionary, base: Dictionary, i: int) -> Dictionary:
	var out := base.duplicate()
	for attr in rules:
		var r: Array = rules[attr]
		match attr:
			"shape":
				var cyc: Array = r[1]
				out["shape"] = cyc[i % cyc.size()]
			"color":
				var cyc: Array = r[1]
				out["color"] = cyc[i % cyc.size()]
			"turn":
				out["turn"] = posmod(base["turn"] + r[1] * i, 360)
			"dots":
				if r[0] == "step":
					out["dots"] = base["dots"] + r[1] * i
				else:
					var cyc: Array = r[1]
					out["dots"] = cyc[i % cyc.size()]
	return out


static func same_shape(a: Dictionary, b: Dictionary) -> bool:
	return a["shape"] == b["shape"] and a["color"] == b["color"] and a["turn"] == b["turn"] and a["dots"] == b["dots"]
