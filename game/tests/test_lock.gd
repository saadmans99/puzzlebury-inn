extends RefCounted
## Code Lock: clue checks, classic puzzle, generator, shipped levels.

const LEVELS_PATH := "res://levels/lock.json"


func test_feedback(t) -> void:
	t.equal(LockPuzzle.feedback(PackedInt32Array([6, 8, 2]), PackedInt32Array([0, 4, 2])), Vector2i(1, 0))
	t.equal(LockPuzzle.feedback(PackedInt32Array([2, 0, 6]), PackedInt32Array([0, 4, 2])), Vector2i(0, 2))
	t.equal(LockPuzzle.feedback(PackedInt32Array([7, 3, 8]), PackedInt32Array([0, 4, 2])), Vector2i(0, 0))


func test_classic_puzzle(t) -> void:
	# The well-known 3-digit lock riddle; its answer is 042.
	var p := LockPuzzle.new()
	p.digits = 3
	for c in [[[6, 8, 2], 1, 0], [[6, 1, 4], 0, 1], [[2, 0, 6], 0, 2], [[7, 3, 8], 0, 0], [[3, 8, 0], 0, 1]]:
		p.clues.append({"type": "guess", "g": PackedInt32Array(c[0]), "right": c[1], "close": c[2]})
	var sols := p.solutions()
	t.equal(sols.size(), 1)
	t.equal(Array(sols[0]), [0, 4, 2])
	t.equal(p.clue_text(p.clues[0]), "One number is right and in the right place.")
	t.equal(p.clue_text(p.clues[2]), "Two numbers are right but in the wrong places.")
	t.equal(p.clue_text(p.clues[3]), "Nothing is right.")


func test_number_clues(t) -> void:
	var code := PackedInt32Array([8, 3, 4])
	t.check(LockPuzzle.check({"type": "sum", "n": 15}, code), "sum")
	t.check(LockPuzzle.check({"type": "even", "n": 2}, code), "even count")
	t.check(LockPuzzle.check({"type": "double", "a": 0, "b": 2}, code), "8 is double 4")
	t.check(LockPuzzle.check({"type": "bigger", "a": 2, "b": 1}, code), "4 > 3")
	t.check(not LockPuzzle.check({"type": "rising"}, code), "not rising")
	t.check(LockPuzzle.check({"type": "lacks", "d": 9}, code), "no 9")


func test_generator(t) -> void:
	var rng := RandomNumberGenerator.new()
	var made := 0
	for seed in 20:
		rng.seed = seed
		var d := LockGenerator.generate(3, rng, {"types": ["guess", "sum", "even", "has", "lacks", "double"]})
		if d.is_empty():
			continue
		made += 1
		var p := LockPuzzle.from_dict(d)
		var sols := p.solutions()
		t.equal(sols.size(), 1, "seed %d unique" % seed)
		t.equal(Array(sols[0]), Array(p.solution), "seed %d stored code" % seed)
	t.check(made >= 12, "generator succeeds often (%d/20)" % made)


func test_shipped_levels(t) -> void:
	if not FileAccess.file_exists(LEVELS_PATH):
		t.check(false, "missing " + LEVELS_PATH)
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(LEVELS_PATH))
	t.check(data is Array and data.size() >= 8, "8+ levels")
	for d in data:
		var p := LockPuzzle.from_dict(d)
		var sols := p.solutions()
		t.equal(sols.size(), 1, "level %s has one code" % p.id)
		if sols.size() == 1:
			t.equal(Array(sols[0]), Array(p.solution), "level %s stored code" % p.id)


## Hint 2 marks only what single clues say: always true, and never the whole code
## (QA: the old hint circled exactly the code's digits).
func test_hint_facts_are_true_but_not_the_answer(t) -> void:
	var locks: Array = JSON.parse_string(FileAccess.get_file_as_string("res://levels/lock.json"))
	var rng := RandomNumberGenerator.new()
	for k in 12:   # plus some daily-style locks
		rng.seed = hash("daily-lock-%d" % k)
		var d := LockGenerator.generate(3, rng, {"types": ["guess", "sum", "even", "has", "lacks"], "min_facts": 1, "min_clues": 3, "max_clues": 6})
		if not d.is_empty():
			locks.append(d)
	for d in locks:
		var p := LockPuzzle.from_dict(d)
		var f := p.direct_facts()
		for v in f["never"]:
			t.check(not p.solution.has(v), "%s: crossed %d is really not in the code" % [p.id, v])
		for v in f["always"]:
			t.check(p.solution.has(v), "%s: circled %d is really in the code" % [p.id, v])
		t.check((f["always"] as Array).size() < p.digits, "%s: hint 2 doesn't circle the whole code" % p.id)
		var nxt := p.next_clue(f["never"], f["always"])
		t.check(nxt >= 0 or not p.shared_clues().is_empty() or p.number_clue() >= 0, "%s: hint 2 has a clue to point at" % p.id)
