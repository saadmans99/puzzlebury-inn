extends RefCounted
## Library: number families, distractors, shape patterns, riddles, shipped levels.

const LEVELS_PATH := "res://levels/library.json"


func test_families_fit_themselves(t) -> void:
	var rng := RandomNumberGenerator.new()
	for f in PatternPuzzle.FAMILIES:
		for seed in 5:
			rng.seed = seed
			var s: Array = PatternPuzzle.make_numbers(f, 6, rng)[0]
			t.check(PatternPuzzle.fits_numbers(f, s), "%s fits itself: %s" % [f, str(s)])


func test_number_levels_have_one_answer(t) -> void:
	var rng := RandomNumberGenerator.new()
	for seed in 30:
		rng.seed = seed
		var d := LibraryGenerator.numbers_level(PatternPuzzle.FAMILIES, 6, seed % 2 == 0, rng)
		if d.is_empty():
			continue
		var p := PatternPuzzle.from_dict(d)
		var fitting := 0
		for o in p.options:
			var s := p.terms.duplicate()
			s[p.blank] = o
			if PatternPuzzle.fits_any_number_rule(s):
				fitting += 1
		t.equal(fitting, 1, "seed %d: exactly one option fits a rule" % seed)
		t.equal(p.options[p.answer], p.terms[p.blank], "seed %d answer" % seed)


func test_shape_levels(t) -> void:
	var rng := RandomNumberGenerator.new()
	for seed in 20:
		rng.seed = seed
		var d := LibraryGenerator.shapes_level(1 + seed % 3, 6, rng)
		if d.is_empty():
			continue
		var p := PatternPuzzle.from_dict(d)
		var same := 0
		for o in p.options:
			if PatternPuzzle.same_shape(o, p.terms[p.blank]):
				same += 1
		t.equal(same, 1, "seed %d: one option matches" % seed)
		t.check(PatternPuzzle.same_shape(p.options[p.answer], p.terms[p.blank]), "seed %d answer" % seed)


func test_riddle_letters(t) -> void:
	var rng := RandomNumberGenerator.new()
	for i in LibraryGenerator.RIDDLES.size():
		var d := LibraryGenerator.riddle_level(i, 3, rng)
		var pool: Array = d["letters"].duplicate()
		for ch in str(d["a"]):
			var k := pool.find(ch)
			t.check(k >= 0, "riddle %s: letter %s available" % [d["a"], ch])
			if k >= 0:
				pool.remove_at(k)
		t.equal(pool.size(), 3, "riddle %s: 3 decoys" % d["a"])


func test_shipped_levels(t) -> void:
	if not FileAccess.file_exists(LEVELS_PATH):
		t.check(false, "missing " + LEVELS_PATH)
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(LEVELS_PATH))
	t.check(data is Array and data.size() >= 10, "10+ levels")
	for d in data:
		if d["kind"] == "riddle":
			t.check(str(d["a"]).length() > 0, "riddle has an answer")
		else:
			var p := PatternPuzzle.from_dict(d)
			t.check(p.answer >= 0 and p.answer < p.options.size(), "level %s answer index" % p.id)
