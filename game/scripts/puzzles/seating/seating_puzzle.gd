class_name SeatingPuzzle
extends RefCounted
## Seating puzzle data and rule checks. Pure logic (no nodes) so the solver,
## generator and tests can run headless.
##
## Layout: `rows` (1 = a bench, 2 = both sides of a table) by `cols` seats.
## Row 0 is the window side. "Next to" = side by side in the same row;
## "across" = the facing seat in the other row.
##
## Seat features (tags): window (row 0 under a window), fire (column nearest the
## fireplace), end (no neighbor on one side), lamp (column under a lamp),
## plant (seat beside a plant), view (row 1, facing the windows).
##
## Wish types (rule["type"]):
##   tag / not_tag (tag), either (tag, tag2)            -> about the guest's own seat
##   next / apart / across / not_across /
##   same_side / other_side / near (b)                   -> about one other guest
##   between (b, c)                                      -> neighbors are exactly b and c
##   next_trait / apart_trait / across_trait (trait)     -> about anyone with a trait
##   alone / crowd                                       -> empty / full seats beside them
## A rule may carry "why", a short reason shown after the wish.

enum Status { PENDING, OK, BROKEN }

const TAG_WINDOW := "window"
const TAG_FIRE := "fire"
const TAG_END := "end"
const TAG_LAMP := "lamp"
const TAG_PLANT := "plant"
const TAG_VIEW := "view"

const UNARY := ["tag", "not_tag", "either"]
const PAIR := ["next", "apart", "across", "not_across", "same_side", "other_side", "near"]
const TRAIT_RULES := ["next_trait", "apart_trait", "across_trait"]
const SYMMETRIC := ["next", "apart", "across", "not_across", "same_side", "other_side", "near"]

const WANT_TAG := {
	"window": "wants a window seat", "fire": "wants a seat by the fireplace",
	"end": "wants an end seat", "lamp": "wants to sit under a lamp",
	"plant": "wants the seat by the plant", "view": "wants to face the window",
}
const AVOID_TAG := {
	"window": "won't sit by a window", "fire": "won't sit by the fireplace",
	"end": "won't take an end seat", "lamp": "won't sit under a lamp",
	"plant": "won't sit by the plant", "view": "won't face the window",
}
const TAG_NOUN := {
	"window": "a window seat", "fire": "a fireplace seat", "end": "an end seat",
	"lamp": "a seat under a lamp", "plant": "the seat by the plant", "view": "a seat facing the window",
}

var id := ""
var tip := ""
var layout_spec := {}
var cols := 0
var rows := 1
var seat_cells: Array[Vector2i] = []
var seat_tags: Array[PackedStringArray] = []
var neighbors: Array[PackedInt32Array] = []
var across: PackedInt32Array = PackedInt32Array()
var guests: Array[Dictionary] = []   # {id, name, color: Color, traits: Array}
var rules: Array[Dictionary] = []    # {type, a, b, c, tag, tag2, trait, why}; a owns the wish
var solution: PackedInt32Array = PackedInt32Array()   # one valid seat per guest (any valid seating wins)

var _rel := {}   # pair type -> PackedByteArray (n*n) of which seat pairs satisfy it


static func from_dict(d: Dictionary) -> SeatingPuzzle:
	var p := SeatingPuzzle.new()
	p.id = str(d.get("id", ""))
	p.tip = str(d.get("tip", ""))
	p.build_layout(d["layout"])
	for g in d["guests"]:
		p.add_guest(str(g["id"]))
	for r in d["rules"]:
		var rule := make_rule(str(r["type"]), int(r["a"]), int(r.get("b", -1)), str(r.get("tag", "")))
		rule["c"] = int(r.get("c", -1))
		rule["tag2"] = str(r.get("tag2", ""))
		rule["trait"] = str(r.get("trait", ""))
		rule["why"] = str(r.get("why", ""))
		p.rules.append(rule)
	p.solution = _ints(d.get("solution", []))
	return p


static func make_rule(type: String, a: int, b := -1, tag := "") -> Dictionary:
	return {"type": type, "a": a, "b": b, "c": -1, "tag": tag, "tag2": "", "trait": "", "why": ""}


func add_guest(cast_id: String) -> void:
	guests.append({"id": cast_id, "name": Cast.display_name(cast_id), "color": Cast.color(cast_id),
		"traits": Cast.traits(cast_id)})


func to_dict() -> Dictionary:
	var gs := []
	for g in guests:
		gs.append({"id": g["id"]})
	var rs := []
	for r in rules:
		var out := {"type": r["type"], "a": r["a"]}
		for k in ["b", "c"]:
			if r[k] >= 0:
				out[k] = r[k]
		for k in ["tag", "tag2", "trait", "why"]:
			if r[k] != "":
				out[k] = r[k]
		rs.append(out)
	var d := {"id": id, "layout": layout_spec, "guests": gs, "rules": rs, "solution": Array(solution)}
	if tip != "":
		d["tip"] = tip
	return d


## spec: {cols, rows, windows: [col], fire: "left"|"right"|"", lamps: [col], plants: [[col,row]], missing: [[col,row]]}
func build_layout(spec: Dictionary) -> void:
	layout_spec = spec.duplicate(true)
	cols = int(spec["cols"])
	rows = int(spec.get("rows", 1))
	var windows := _ints(spec.get("windows", []))
	var lamps := _ints(spec.get("lamps", []))
	var fire := str(spec.get("fire", ""))
	var plants := {}
	for pl in spec.get("plants", []):
		plants[Vector2i(int(pl[0]), int(pl[1]))] = true
	var missing := {}
	for m in spec.get("missing", []):
		missing[Vector2i(int(m[0]), int(m[1]))] = true

	seat_cells.clear()
	seat_tags.clear()
	var index_of := {}
	for row in rows:
		for col in cols:
			var cell := Vector2i(col, row)
			if missing.has(cell):
				continue
			var tags := PackedStringArray()
			if row == 0 and windows.has(col):
				tags.append(TAG_WINDOW)
			if (fire == "left" and col == 0) or (fire == "right" and col == cols - 1):
				tags.append(TAG_FIRE)
			if lamps.has(col):
				tags.append(TAG_LAMP)
			if plants.has(cell):
				tags.append(TAG_PLANT)
			if row == 1 and not windows.is_empty():
				tags.append(TAG_VIEW)
			index_of[cell] = seat_cells.size()
			seat_cells.append(cell)
			seat_tags.append(tags)

	neighbors.clear()
	across = PackedInt32Array()
	for i in seat_cells.size():
		var cell := seat_cells[i]
		var n := PackedInt32Array()
		for dx in [-1, 1]:
			var other := Vector2i(cell.x + dx, cell.y)
			if index_of.has(other):
				n.append(index_of[other])
		neighbors.append(n)
		if n.size() < 2:
			seat_tags[i].append(TAG_END)
		var facing := Vector2i(cell.x, 1 - cell.y)
		across.append(index_of[facing] if rows == 2 and index_of.has(facing) else -1)
	_build_relations()


func _build_relations() -> void:
	var n := seat_count()
	_rel.clear()
	for type in PAIR:
		var m := PackedByteArray()
		m.resize(n * n)
		for s in n:
			for t in n:
				if s != t and _pair_holds(type, s, t):
					m[s * n + t] = 1
		_rel[type] = m


func _pair_holds(type: String, s: int, t: int) -> bool:
	match type:
		"next": return neighbors[s].has(t)
		"apart": return not neighbors[s].has(t)
		"across": return across[s] == t
		"not_across": return across[s] != t
		"same_side": return seat_cells[s].y == seat_cells[t].y
		"other_side": return seat_cells[s].y != seat_cells[t].y
		"near": return neighbors[s].has(t) or across[s] == t
	return false


func pair_ok(type: String, s: int, t: int) -> bool:
	return _rel[type][s * seat_count() + t] == 1


func seat_count() -> int:
	return seat_cells.size()


func guest_count() -> int:
	return guests.size()


func has_feature(tag: String) -> bool:
	for tags in seat_tags:
		if tags.has(tag):
			return true
	return false


func guest_has_trait(g: int, t: String) -> bool:
	return (guests[g]["traits"] as Array).has(t)


## Guests (other than `except`) who have trait t.
func trait_members(t: String, except := -1) -> PackedInt32Array:
	var out := PackedInt32Array()
	for g in guest_count():
		if g != except and guest_has_trait(g, t):
			out.append(g)
	return out


func unary_ok(rule: Dictionary, s: int) -> bool:
	match rule["type"]:
		"tag": return seat_tags[s].has(rule["tag"])
		"not_tag": return not seat_tags[s].has(rule["tag"])
		"either": return seat_tags[s].has(rule["tag"]) or seat_tags[s].has(rule["tag2"])
	return true


func empty_assignment() -> PackedInt32Array:
	var a := PackedInt32Array()
	a.resize(guests.size())
	a.fill(-1)
	return a


func occupancy(pos: PackedInt32Array) -> PackedInt32Array:
	var occ := PackedInt32Array()
	occ.resize(seat_count())
	occ.fill(-1)
	for g in pos.size():
		if pos[g] >= 0:
			occ[pos[g]] = g
	return occ


## Status for live feedback with a partial seating. With everyone seated it is never PENDING.
func rule_status(rule: Dictionary, pos: PackedInt32Array, occ: PackedInt32Array) -> Status:
	var a: int = rule["a"]
	var sa := pos[a]
	if sa < 0:
		return Status.PENDING
	var type: String = rule["type"]
	if UNARY.has(type):
		return Status.OK if unary_ok(rule, sa) else Status.BROKEN
	if PAIR.has(type):
		var sb := pos[rule["b"]]
		if sb < 0:
			# Still waiting, but every seat that would work may already be taken by others.
			if type in ["next", "across", "near"] and not _free_seat_where(type, sa, occ):
				return Status.BROKEN
			return Status.PENDING
		return Status.OK if pair_ok(type, sa, sb) else Status.BROKEN
	match type:
		"between":
			var sb := pos[rule["b"]]
			var sc := pos[rule["c"]]
			if neighbors[sa].size() < 2:
				return Status.BROKEN
			for n in neighbors[sa]:
				if occ[n] >= 0 and occ[n] != rule["b"] and occ[n] != rule["c"]:
					return Status.BROKEN   # someone else took a side seat
			for s in [sb, sc]:
				if s >= 0 and not neighbors[sa].has(s):
					return Status.BROKEN
			if sb < 0 or sc < 0:
				return Status.PENDING
			return Status.OK
		"apart_trait":
			for n in neighbors[sa]:
				if occ[n] >= 0 and guest_has_trait(occ[n], rule["trait"]):
					return Status.BROKEN
			return Status.OK
		"next_trait":
			var open := false
			for n in neighbors[sa]:
				if occ[n] >= 0 and guest_has_trait(occ[n], rule["trait"]):
					return Status.OK
				open = open or occ[n] < 0
			return Status.BROKEN if not open or _all_seated(trait_members(rule["trait"], a), pos) else Status.PENDING
		"across_trait":
			var x := across[sa]
			if x < 0:
				return Status.BROKEN
			if occ[x] >= 0 and guest_has_trait(occ[x], rule["trait"]):
				return Status.OK
			return Status.BROKEN if occ[x] >= 0 or _all_seated(trait_members(rule["trait"], a), pos) else Status.PENDING
		"alone":
			for n in neighbors[sa]:
				if occ[n] >= 0:
					return Status.BROKEN
			return Status.OK
		"crowd":
			if neighbors[sa].size() < 2:
				return Status.BROKEN
			var full := true
			for n in neighbors[sa]:
				if occ[n] < 0:
					full = false
			if full:
				return Status.OK
			return Status.BROKEN if _all_seated(PackedInt32Array(range(guest_count())), pos) else Status.PENDING
	push_error("Unknown rule type %s" % type)
	return Status.PENDING


## Is there an empty seat t with pair relation `type` to seat s?
func _free_seat_where(type: String, s: int, occ: PackedInt32Array) -> bool:
	for t in seat_count():
		if occ[t] < 0 and pair_ok(type, s, t):
			return true
	return false


func _all_seated(gs: PackedInt32Array, pos: PackedInt32Array) -> bool:
	for g in gs:
		if pos[g] < 0:
			return false
	return true


func is_solved(pos: PackedInt32Array) -> bool:
	var used := {}
	for p in pos:
		if p < 0 or used.has(p):
			return false
		used[p] = true
	var occ := occupancy(pos)
	for r in rules:
		if rule_status(r, pos, occ) != Status.OK:
			return false
	return true


## The wish as a sentence. `name_fmt(g, name)` can decorate names (e.g. BBCode colors);
## `trait_fmt(trait)` likewise for trait words. Without the owner it reads "Wants ...".
func rule_text(rule: Dictionary, name_fmt := Callable(), with_owner := true, trait_fmt := Callable()) -> String:
	var b := _name(rule["b"], name_fmt) if rule["b"] >= 0 else ""
	var c := _name(rule["c"], name_fmt) if rule["c"] >= 0 else ""
	var t: String = rule["trait"]
	if t != "" and trait_fmt.is_valid():
		t = trait_fmt.call(t)
	var body := "?"
	match rule["type"]:
		"tag": body = WANT_TAG.get(rule["tag"], "?")
		"not_tag": body = AVOID_TAG.get(rule["tag"], "?")
		"either": body = "wants %s or %s" % [TAG_NOUN.get(rule["tag"], "?"), TAG_NOUN.get(rule["tag2"], "?")]
		"next": body = "wants to sit next to %s" % b
		"apart": body = "won't sit next to %s" % b
		"across": body = "wants to sit across from %s" % b
		"not_across": body = "won't sit across from %s" % b
		"same_side": body = "wants to sit on the same side of the table as %s" % b
		"other_side": body = "wants to sit on the other side of the table from %s" % b
		"near": body = "wants to be next to or across from %s" % b
		"between": body = "wants to sit between %s and %s" % [b, c]
		"next_trait": body = "wants to sit next to someone %s" % t
		"apart_trait": body = "won't sit next to anyone %s" % t
		"across_trait": body = "wants to sit across from someone %s" % t
		"alone": body = "wants no neighbors"
		"crowd": body = "wants neighbors on both sides"
	if with_owner:
		return "%s %s." % [_name(rule["a"], name_fmt), body]
	return body.substr(0, 1).to_upper() + body.substr(1) + "."


func _name(g: int, name_fmt: Callable) -> String:
	var n: String = guests[g]["name"]
	return name_fmt.call(g, n) if name_fmt.is_valid() else n


static func _ints(arr) -> PackedInt32Array:
	var out := PackedInt32Array()
	for v in arr:
		out.append(int(v))
	return out
