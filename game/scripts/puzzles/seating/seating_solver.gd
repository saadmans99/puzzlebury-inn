class_name SeatingSolver
extends RefCounted
## Backtracking solver. Counts solutions up to a limit, which is how a puzzle is
## proven to have exactly one answer.

var first_solution := PackedInt32Array()
var nodes := 0

var _p: SeatingPuzzle
var _pos := PackedInt32Array()
var _occ := PackedInt32Array()
var _order := PackedInt32Array()
var _check_at: Array = []     # depth -> rules fully decided once that depth is placed
var _alone_rules: Array = []
var _count := 0
var _limit := 2


func count_solutions(p: SeatingPuzzle, limit := 2) -> int:
	_p = p
	_limit = limit
	_count = 0
	nodes = 0
	first_solution = PackedInt32Array()
	_pos = p.empty_assignment()
	_occ = PackedInt32Array()
	_occ.resize(p.seat_count())
	_occ.fill(-1)

	# Place the most constrained guests first.
	var weight := {}
	for g in p.guest_count():
		weight[g] = 0
	for r in p.rules:
		weight[r["a"]] += 2
		if r["b"] >= 0:
			weight[r["b"]] += 1
	var order := range(p.guest_count())
	order.sort_custom(func(x, y): return weight[x] > weight[y])
	_order = PackedInt32Array(order)

	var depth_of := {}
	for d in _order.size():
		depth_of[_order[d]] = d
	_check_at = []
	for d in _order.size():
		_check_at.append([])
	_alone_rules = []
	for r in p.rules:
		if r["type"] == "alone":
			_alone_rules.append(r)
			continue
		var d: int = depth_of[r["a"]]
		if r["b"] >= 0:
			d = max(d, depth_of[r["b"]])
		_check_at[d].append(r)

	_search(0)
	return _count


func _search(depth: int) -> void:
	if _count >= _limit:
		return
	if depth == _order.size():
		_count += 1
		if first_solution.is_empty():
			first_solution = _pos.duplicate()
		return
	var g := _order[depth]
	for s in _p.seat_count():
		if _occ[s] >= 0:
			continue
		nodes += 1
		_pos[g] = s
		_occ[s] = g
		if _consistent(depth):
			_search(depth + 1)
		_pos[g] = -1
		_occ[s] = -1
		if _count >= _limit:
			return


func _consistent(depth: int) -> bool:
	for r in _check_at[depth]:
		if _p.rule_status(r, _pos, _occ) != SeatingPuzzle.Status.OK:
			return false
	# "No neighbors" can break whenever anyone sits down, so check it every step.
	for r in _alone_rules:
		if _p.rule_status(r, _pos, _occ) == SeatingPuzzle.Status.BROKEN:
			return false
	return true
