extends RefCounted
## Seating puzzle logic: layout, wishes, engine vs brute force, generator, shipped levels, hints.

const LEVELS_PATH := "res://levels/seating.json"
const S := SeatingPuzzle.Status


func _table() -> SeatingPuzzle:
	var p := SeatingPuzzle.new()
	p.build_layout({"cols": 3, "rows": 2, "windows": [1], "fire": "left", "lamps": [2], "plants": [[0, 1]]})
	return p


func _with_guests(p: SeatingPuzzle, ids: Array) -> SeatingPuzzle:
	for id in ids:
		p.add_guest(id)
	return p


func test_layout_neighbors_and_tags(t) -> void:
	var p := _table()
	t.equal(p.seat_count(), 6)
	t.equal(Array(p.neighbors[1]), [0, 2])
	t.equal(p.across[1], 4)
	t.check(p.seat_tags[1].has("window"), "middle top seat is a window seat")
	t.check(p.seat_tags[0].has("fire") and p.seat_tags[3].has("fire"), "left column is by the fire")
	t.check(p.seat_tags[2].has("lamp") and p.seat_tags[5].has("lamp"), "lamp covers its column")
	t.check(p.seat_tags[3].has("plant"), "plant seat")
	t.check(p.seat_tags[4].has("view") and not p.seat_tags[1].has("view"), "near side faces the window")
	t.check(p.seat_tags[0].has("end") and not p.seat_tags[1].has("end"), "end tags")


func test_missing_seat_changes_ends(t) -> void:
	var p := SeatingPuzzle.new()
	p.build_layout({"cols": 3, "rows": 1, "missing": [[1, 0]]})
	t.equal(p.seat_count(), 2)
	t.equal(p.neighbors[0].size(), 0, "gap breaks adjacency")


func test_rule_status(t) -> void:
	var p := _with_guests(_table(), ["smokey", "duchess", "chilly", "bob"])
	# Smokey top-middle (window), Duchess facing him, Chilly top-left (fire), Bob waiting.
	var pos := PackedInt32Array([1, 4, 0, -1])
	var occ := p.occupancy(pos)
	t.equal(p.rule_status(SeatingPuzzle.make_rule("across", 0, 1), pos, occ), S.OK)
	t.equal(p.rule_status(SeatingPuzzle.make_rule("next", 0, 1), pos, occ), S.BROKEN)
	t.equal(p.rule_status(SeatingPuzzle.make_rule("next", 0, 3), pos, occ), S.PENDING)
	t.equal(p.rule_status(SeatingPuzzle.make_rule("same_side", 0, 2), pos, occ), S.OK)
	t.equal(p.rule_status(SeatingPuzzle.make_rule("other_side", 0, 1), pos, occ), S.OK)
	t.equal(p.rule_status(SeatingPuzzle.make_rule("near", 2, 0), pos, occ), S.OK)
	var apart := SeatingPuzzle.make_rule("apart_trait", 1)
	apart["trait"] = "smelly"
	t.equal(p.rule_status(apart, pos, occ), S.OK, "Duchess has no smelly neighbor yet")
	apart["a"] = 2
	t.equal(p.rule_status(apart, pos, occ), S.BROKEN, "Chilly sits beside smelly Smokey")
	var either := SeatingPuzzle.make_rule("either", 2, -1, "lamp")
	either["tag2"] = "fire"
	t.equal(p.rule_status(either, pos, occ), S.OK)
	var between := SeatingPuzzle.make_rule("between", 0, 2)
	between["c"] = 3
	t.equal(p.rule_status(between, pos, occ), S.PENDING)
	t.equal(p.rule_status(SeatingPuzzle.make_rule("crowd", 0), pos, occ), S.PENDING)
	t.equal(p.rule_status(SeatingPuzzle.make_rule("alone", 1), pos, occ), S.OK)
	# Red as soon as it can't come true: both of Duchess's side seats are taken by others.
	var pos2 := PackedInt32Array([3, 4, 5, -1])   # Smokey, Duchess, Chilly along the near side
	var occ2 := p.occupancy(pos2)
	t.equal(p.rule_status(SeatingPuzzle.make_rule("next", 1, 3), pos2, occ2), S.BROKEN, "no free seat beside Duchess for Bob")
	t.equal(p.rule_status(SeatingPuzzle.make_rule("near", 1, 3), pos2, occ2), S.PENDING, "Bob could still sit across")
	var between2 := SeatingPuzzle.make_rule("between", 1, 0)
	between2["c"] = 3
	t.equal(p.rule_status(between2, pos2, occ2), S.BROKEN, "Chilly took a side seat Bob would need")


## A partial seating copied from a valid answer never shows a red wish.
func test_no_false_red_on_the_way_to_an_answer(t) -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(LEVELS_PATH))
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for d in data:
		var p := SeatingPuzzle.from_dict(d)
		for sol in SeatingLogic.new(p).solutions([], 5):
			for trial in 25:
				var pos := p.empty_assignment()
				for g in p.guest_count():
					if rng.randf() < 0.5:
						pos[g] = sol[g]
				var occ := p.occupancy(pos)
				for r in p.rules:
					if p.rule_status(r, pos, occ) == S.BROKEN:
						t.check(false, "level %s: '%s' red although the seating can still work" % [p.id, p.rule_text(r)])


func test_engine_matches_brute_force(t) -> void:
	var rng := RandomNumberGenerator.new()
	var compared := 0
	var specs := [
		{"cols": 3, "rows": 2, "windows": [0, 2], "fire": "left", "lamps": [1]},
		{"cols": 5, "rows": 1, "windows": [1, 2], "fire": "right", "plants": [[4, 0]]},
	]
	for seed in 30:
		rng.seed = seed
		var spec: Dictionary = specs[seed % 2]
		# Generate with a loose solution cap so counts above 1 get compared too.
		var d := SeatingGenerator.generate(spec, 5 if seed % 2 == 0 else 4, rng, {"max_solutions": 4, "max_trials": 9})
		if d.is_empty():
			continue
		var p := SeatingPuzzle.from_dict(d)
		var fast := SeatingLogic.new(p).count_solutions([], 100)
		var slow := SeatingSolver.new().count_solutions(p, 100)
		t.equal(fast, slow, "seed %d engine vs brute force" % seed)
		# Drop a wish: counts must still agree (catches unsound pruning).
		p.rules.remove_at(0)
		t.equal(SeatingLogic.new(p).count_solutions([], 100), SeatingSolver.new().count_solutions(p, 100), "seed %d minus one wish" % seed)
		compared += 1
	t.check(compared >= 10, "compared enough puzzles (%d)" % compared)


func test_generator_respects_solution_cap(t) -> void:
	var rng := RandomNumberGenerator.new()
	var made := 0
	for seed in 12:
		rng.seed = 100 + seed
		var d := SeatingGenerator.generate({"cols": 4, "rows": 2, "windows": [1, 2], "fire": "left", "lamps": [3]}, 6, rng, {"max_solutions": 2})
		if d.is_empty():
			continue
		made += 1
		var p := SeatingPuzzle.from_dict(d)
		var n := SeatingLogic.new(p).count_solutions([], 10)
		t.check(n >= 1 and n <= 2, "seed %d has 1-2 seatings (%d)" % [seed, n])
		t.check(p.is_solved(p.solution), "seed %d stored seating valid" % seed)
	t.check(made >= 4, "generator succeeds often enough (%d/12)" % made)


func test_shipped_levels(t) -> void:
	if not FileAccess.file_exists(LEVELS_PATH):
		t.check(false, "missing " + LEVELS_PATH)
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(LEVELS_PATH))
	t.check(data is Array and data.size() >= 12, "12+ levels")
	var prev_score := -1
	for d in data:
		var p := SeatingPuzzle.from_dict(d)
		var n := SeatingLogic.new(p).count_solutions([], 10)
		t.check(n >= 1 and n <= 3, "level %s has 1-3 valid seatings (%d)" % [p.id, n])
		t.check(p.is_solved(p.solution), "level %s stored seating valid" % p.id)
		var grade := SeatingLogic.new(p).grade(3)
		t.check(grade["ok"], "level %s solvable by logic" % p.id)
		var per := {}
		for r in p.rules:
			per[r["a"]] = per.get(r["a"], 0) + 1
			t.check(r["b"] < p.guest_count() and r["c"] < p.guest_count(), "level %s rule refs valid" % p.id)
		for g in per:
			t.check(per[g] <= 2, "level %s: guest %d has at most 2 wishes" % [p.id, g])
		if grade["ok"]:
			t.check(grade["score"] >= prev_score - 2, "level %s not much easier than the one before" % p.id)
			prev_score = grade["score"]
		# Personality consistency: nobody wants to be close to someone they can't stand.
		for r in p.rules:
			if r["type"] in ["next", "across", "near", "same_side", "between"]:
				for other in [r["b"], r["c"]]:
					if other >= 0:
						t.check(not SeatingGenerator._dislikes(p, r["a"], other),
							"level %s: %s" % [p.id, p.rule_text(r)])


func test_hints_point_to_a_real_answer(t) -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(LEVELS_PATH))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for d in data:
		var p := SeatingPuzzle.from_dict(d)
		# Start from a partial, correct seating: some guests already in their answer seats.
		var pos := p.empty_assignment()
		for g in p.guest_count():
			if rng.randf() < 0.3:
				pos[g] = p.solution[g]
		var logic := SeatingLogic.new(p)
		var e := logic.explain(pos)
		if e["kind"] == "done":
			continue
		t.check(e.has("guest") and pos[e["guest"]] < 0, "level %s hint is about a waiting guest" % p.id)
		var pos2 := pos.duplicate()
		pos2[e["guest"]] = e["seat"]
		t.check(SeatingLogic.new(p).count_solutions(SeatingLogic.new(p).domains(pos2), 1) == 1, "level %s hinted seat keeps the table solvable" % p.id)
		t.check((e["seats"] as PackedInt32Array).has(e["seat"]), "level %s candidate seats include the answer" % p.id)


## Hints name the wish behind the deduction. A "pair" step must come from a wish that links
## the hinted guest to someone else (QA found "DJ Wub and DJ Wub are linked").
func test_hint_key_wish_fits_the_step(t) -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(LEVELS_PATH))
	var steps := 0
	for d in data:
		var p := SeatingPuzzle.from_dict(d)
		var pos := p.empty_assignment()
		for _n in p.guest_count():
			var e := SeatingLogic.new(p).explain(pos)
			if not e.has("guest"):
				break
			var g: int = e["guest"]
			var key: int = e.get("key", -1)
			if e["kind"] == "deduce" and e["tech"] in ["direct", "pair", "group"]:
				t.check(key >= 0, "level %s: %s step has a key wish" % [p.id, e["tech"]])
			if key >= 0:
				var r: Dictionary = p.rules[key]
				# "No neighbors" / "neighbors on both sides" push everyone around: they involve anyone.
				var involved: bool = r["a"] == g or r["b"] == g or r["c"] == g or r["type"] in ["alone", "crowd"] \
					or (r["trait"] != "" and p.guest_has_trait(g, r["trait"]))
				t.check(involved, "level %s: key wish '%s' involves %s" % [p.id, p.rule_text(r), p.guests[g]["name"]])
				if e["tech"] == "pair":
					var other: int = r["b"] if r["a"] == g else r["a"]
					t.check(r["b"] >= 0 and other != g, "level %s: pair step names a second guest (%s)" % [p.id, p.rule_text(r)])
			pos[g] = e["seat"]
			steps += 1
	t.check(steps > 50, "walked enough hint steps (%d)" % steps)
