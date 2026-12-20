class_name SeatingPuzzle
extends RefCounted
## Seating puzzle data and rule checks. Pure logic (no nodes) so the solver,
## generator and tests can run headless.
##
## Layout: `rows` (1 = a bench along the window, 2 = both sides of a table) by
## `cols` seats. Row 0 is the window side. "Next to" means side by side in the
## same row; "across" means the facing seat in the other row.

enum Status { PENDING, OK, BROKEN }

const TAG_WINDOW := "window"
const TAG_FIRE := "fire"
const TAG_END := "end"

var id := ""
var tip := ""
var layout_spec := {}
var cols := 0
var rows := 1
var seat_cells: Array[Vector2i] = []
var seat_tags: Array[PackedStringArray] = []
var neighbors: Array[PackedInt32Array] = []
var across: PackedInt32Array = PackedInt32Array()
var guests: Array[Dictionary] = []   # {name, color: Color, acc}
var rules: Array[Dictionary] = []    # {type, a, b, tag}; a is the guest who owns the wish
var solution: PackedInt32Array = PackedInt32Array()   # seat index per guest


static func from_dict(d: Dictionary) -> SeatingPuzzle:
	var p := SeatingPuzzle.new()
	p.id = str(d.get("id", ""))
	p.tip = str(d.get("tip", ""))
	p.build_layout(d["layout"])
	for g in d["guests"]:
		p.guests.append({"name": str(g["name"]), "color": Color(str(g["color"])), "acc": str(g["acc"])})
	for r in d["rules"]:
		p.rules.append(make_rule(str(r["type"]), int(r["a"]), int(r.get("b", -1)), str(r.get("tag", ""))))
	p.solution = _ints(d.get("solution", []))
	return p


static func make_rule(type: String, a: int, b := -1, tag := "") -> Dictionary:
	return {"type": type, "a": a, "b": b, "tag": tag}


func to_dict() -> Dictionary:
	var gs := []
	for g in guests:
		gs.append({"name": g["name"], "color": "#" + (g["color"] as Color).to_html(false), "acc": g["acc"]})
	var rs := []
	for r in rules:
		var out := {"type": r["type"], "a": r["a"]}
		if r["b"] >= 0:
			out["b"] = r["b"]
		if r["tag"] != "":
			out["tag"] = r["tag"]
		rs.append(out)
	var d := {"id": id, "layout": layout_spec, "guests": gs, "rules": rs, "solution": Array(solution)}
	if tip != "":
		d["tip"] = tip
	return d


## spec: {cols, rows, windows: [col...], fire: "left"|"right"|"", missing: [[col,row]...]}
func build_layout(spec: Dictionary) -> void:
	layout_spec = spec.duplicate(true)
	cols = int(spec["cols"])
	rows = int(spec.get("rows", 1))
	var windows := _ints(spec.get("windows", []))
	var fire := str(spec.get("fire", ""))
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


func seat_count() -> int:
	return seat_cells.size()


func guest_count() -> int:
	return guests.size()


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


func rule_status(rule: Dictionary, pos: PackedInt32Array, occ: PackedInt32Array) -> Status:
	var sa := pos[rule["a"]]
	if sa < 0:
		return Status.PENDING
	match rule["type"]:
		"tag":
			return Status.OK if seat_tags[sa].has(rule["tag"]) else Status.BROKEN
		"not_tag":
			return Status.BROKEN if seat_tags[sa].has(rule["tag"]) else Status.OK
		"alone":
			for n in neighbors[sa]:
				if occ[n] >= 0:
					return Status.BROKEN
			return Status.OK
	var sb := pos[rule["b"]]
	if sb < 0:
		return Status.PENDING
	match rule["type"]:
		"next":
			return Status.OK if neighbors[sa].has(sb) else Status.BROKEN
		"apart":
			return Status.BROKEN if neighbors[sa].has(sb) else Status.OK
		"across":
			return Status.OK if across[sa] == sb else Status.BROKEN
	push_error("Unknown rule type %s" % rule["type"])
	return Status.PENDING


func is_solved(pos: PackedInt32Array) -> bool:
	for p in pos:
		if p < 0:
			return false
	var occ := occupancy(pos)
	for r in rules:
		if rule_status(r, pos, occ) != Status.OK:
			return false
	return true


## Plain sentence for a rule; names are passed through `name_fmt` (e.g. to add BBCode colors).
func rule_text(rule: Dictionary, name_fmt := Callable()) -> String:
	var a := _name(rule["a"], name_fmt)
	var b := _name(rule["b"], name_fmt) if rule["b"] >= 0 else ""
	match rule["type"]:
		"next": return "%s wants to sit next to %s." % [a, b]
		"apart": return "%s won't sit next to %s." % [a, b]
		"across": return "%s wants to sit across from %s." % [a, b]
		"alone": return "%s wants no neighbors." % a
		"tag":
			match rule["tag"]:
				TAG_WINDOW: return "%s wants a window seat." % a
				TAG_FIRE: return "%s wants to sit by the fireplace." % a
				TAG_END: return "%s wants an end seat." % a
		"not_tag":
			match rule["tag"]:
				TAG_WINDOW: return "%s won't sit by a window." % a
				TAG_FIRE: return "%s gets too warm by the fireplace." % a
				TAG_END: return "%s won't take an end seat." % a
	return "?"


func _name(g: int, name_fmt: Callable) -> String:
	var n: String = guests[g]["name"]
	return name_fmt.call(g, n) if name_fmt.is_valid() else n


static func _ints(arr) -> PackedInt32Array:
	var out := PackedInt32Array()
	for v in arr:
		out.append(int(v))
	return out
