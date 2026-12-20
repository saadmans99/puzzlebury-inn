class_name SeatingSolver
extends RefCounted
## Plain brute force: tries every seating and checks it with SeatingPuzzle.is_solved.
## Slow but obviously correct; tests use it to cross-check SeatingLogic on small levels.

var first_solution := PackedInt32Array()

var _p: SeatingPuzzle
var _pos := PackedInt32Array()
var _used := PackedByteArray()
var _count := 0
var _limit := 2


func count_solutions(p: SeatingPuzzle, limit := 2) -> int:
	_p = p
	_limit = limit
	_count = 0
	first_solution = PackedInt32Array()
	_pos = p.empty_assignment()
	_used = PackedByteArray()
	_used.resize(p.seat_count())
	_search(0)
	return _count


func _search(g: int) -> void:
	if _count >= _limit:
		return
	if g == _p.guest_count():
		if _p.is_solved(_pos):
			_count += 1
			if first_solution.is_empty():
				first_solution = _pos.duplicate()
		return
	for s in _p.seat_count():
		if _used[s]:
			continue
		_pos[g] = s
		_used[s] = 1
		_search(g + 1)
		_used[s] = 0
		_pos[g] = -1
