extends RefCounted
## Seating puzzle logic: layout, rules, solver uniqueness, generator, shipped levels.

const LEVELS_PATH := "res://levels/seating.json"


func _table() -> SeatingPuzzle:
	var p := SeatingPuzzle.new()
	p.build_layout({"cols": 3, "rows": 2, "windows": [1], "fire": "left"})
	return p


func test_layout_neighbors_and_tags(t) -> void:
	var p := _table()
	t.equal(p.seat_count(), 6)
	# Seat 1 is (col 1, row 0): neighbors 0 and 2, across is seat 4.
	t.equal(Array(p.neighbors[1]), [0, 2])
	t.equal(p.across[1], 4)
	t.check(p.seat_tags[1].has("window"), "middle top seat is a window seat")
	t.check(p.seat_tags[0].has("fire") and p.seat_tags[3].has("fire"), "left column is by the fire")
	t.check(p.seat_tags[0].has("end") and not p.seat_tags[1].has("end"), "end tags")


func test_missing_seat_changes_ends(t) -> void:
	var p := SeatingPuzzle.new()
	p.build_layout({"cols": 3, "rows": 1, "missing": [[1, 0]]})
	t.equal(p.seat_count(), 2)
	t.equal(p.neighbors[0].size(), 0, "gap breaks adjacency")


func test_rule_status(t) -> void:
	var p := _table()
	for i in 3:
		p.guests.append({"name": "G%d" % i, "color": Color.WHITE, "acc": ""})
	var pos := PackedInt32Array([1, 4, -1])
	var occ := p.occupancy(pos)
	var S := SeatingPuzzle.Status
	t.equal(p.rule_status(SeatingPuzzle.make_rule("across", 0, 1), pos, occ), S.OK)
	t.equal(p.rule_status(SeatingPuzzle.make_rule("next", 0, 1), pos, occ), S.BROKEN)
	t.equal(p.rule_status(SeatingPuzzle.make_rule("next", 0, 2), pos, occ), S.PENDING)
	t.equal(p.rule_status(SeatingPuzzle.make_rule("tag", 0, -1, "window"), pos, occ), S.OK)
	t.equal(p.rule_status(SeatingPuzzle.make_rule("not_tag", 1, -1, "fire"), pos, occ), S.OK)
	t.equal(p.rule_status(SeatingPuzzle.make_rule("alone", 0), pos, occ), S.OK)
	pos[2] = 0
	occ = p.occupancy(pos)
	t.equal(p.rule_status(SeatingPuzzle.make_rule("alone", 0), pos, occ), S.BROKEN)


func test_solver_counts(t) -> void:
	var p := SeatingPuzzle.new()
	p.build_layout({"cols": 3, "rows": 1, "windows": [0]})
	for i in 3:
		p.guests.append({"name": "G%d" % i, "color": Color.WHITE, "acc": ""})
	var s := SeatingSolver.new()
	t.equal(s.count_solutions(p, 100), 6, "no rules: 3! seatings")
	p.rules.append(SeatingPuzzle.make_rule("tag", 0, -1, "window"))
	t.equal(s.count_solutions(p, 100), 2)
	p.rules.append(SeatingPuzzle.make_rule("next", 2, 0))
	t.equal(s.count_solutions(p, 100), 1)
	t.equal(Array(s.first_solution), [0, 2, 1])


func test_generator_makes_unique_puzzles(t) -> void:
	var rng := RandomNumberGenerator.new()
	var made := 0
	for seed in 20:
		rng.seed = seed
		var d := SeatingGenerator.generate({"cols": 3, "rows": 2, "windows": [0, 2], "fire": "left"}, 5, rng)
		if d.is_empty():
			continue
		made += 1
		var p := SeatingPuzzle.from_dict(d)
		t.equal(SeatingSolver.new().count_solutions(p), 1, "seed %d unique" % seed)
		t.check(p.is_solved(p.solution), "seed %d stored solution valid" % seed)
	t.check(made >= 10, "generator succeeds most of the time (%d/20)" % made)


func test_shipped_levels_are_unique(t) -> void:
	if not FileAccess.file_exists(LEVELS_PATH):
		t.check(false, "missing " + LEVELS_PATH)
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(LEVELS_PATH))
	t.check(data is Array and data.size() > 0, "levels file has levels")
	for d in data:
		var p := SeatingPuzzle.from_dict(d)
		t.equal(SeatingSolver.new().count_solutions(p), 1, "level %s unique" % p.id)
		t.check(p.is_solved(p.solution), "level %s stored solution valid" % p.id)
		var per := {}
		for r in p.rules:
			per[r["a"]] = per.get(r["a"], 0) + 1
		for g in per:
			t.check(per[g] <= 2, "level %s: guest %d has at most 2 wishes" % [p.id, g])
