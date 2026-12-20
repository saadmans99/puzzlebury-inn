extends RefCounted
## Who's Fibbing: statement truth, solving, generator, shipped levels.

const LEVELS_PATH := "res://levels/fibbing.json"


func _three() -> FibPuzzle:
	# Bob (loud, dusty), Smokey (smelly), Granny (no traits), standing in that order.
	var p := FibPuzzle.new()
	p.suspects.assign(["bob", "smokey", "granny"])
	p.liars = 1
	return p


func test_truth(t) -> void:
	var p := _three()
	var unknown := [-1, -1, -1]
	t.equal(p.truth(FibPuzzle.make("did", 0, 1), 1, unknown), 1)
	t.equal(p.truth(FibPuzzle.make("not", 0, 1), 1, unknown), 0)
	t.equal(p.truth(FibPuzzle.make("trait", 2, -1, -1, "smelly"), 1, unknown), 1)
	t.equal(p.truth(FibPuzzle.make("near", 2), 1, unknown), 1, "Smokey stands next to Granny")
	t.equal(p.truth(FibPuzzle.make("far", 0), 2, unknown), 1, "Granny is not next to Bob")
	t.equal(p.truth(FibPuzzle.make("honest", 0, 2), 1, unknown), -1, "unknown honesty")
	t.equal(p.truth(FibPuzzle.make("fibbing", 0, 2), 1, [1, 1, 0]), 1)
	t.equal(p.truth(FibPuzzle.make("did", 0, 1), -1, unknown), -1, "no culprit chosen yet")


func test_solve_small(t) -> void:
	# Bob: "It wasn't me."  Smokey: "It was Bob."  Granny: "Smokey is telling the truth."
	# Exactly one fibber -> Bob did it and lied.
	var p := _three()
	p.statements.assign([FibPuzzle.make("not", 0, 0), FibPuzzle.make("did", 1, 0), FibPuzzle.make("honest", 2, 1)])
	var sols := p.solutions()
	t.equal(sols.size(), 1)
	t.equal(sols[0]["culprit"], 0)
	t.equal(sols[0]["mask"], 1)
	t.check(p.reason(0)["ok"], "reasoning accepts the real culprit")
	t.check(not p.reason(1)["ok"], "reasoning rules out Smokey")


func test_generator(t) -> void:
	var rng := RandomNumberGenerator.new()
	var made := 0
	for seed in 30:
		rng.seed = seed
		var d := FibGenerator.generate(5, rng, {"liars": 2})
		if d.is_empty():
			continue
		made += 1
		var p := FibPuzzle.from_dict(d)
		var sols := p.solutions()
		t.equal(sols.size(), 1, "seed %d unique" % seed)
		t.equal(sols[0]["culprit"], p.solution["culprit"], "seed %d culprit" % seed)
		t.equal(sols[0]["mask"], FibPuzzle.mask_of(p.solution["liars"]), "seed %d fibbers" % seed)
		t.check(not p.suspects.has(FibPuzzle.INCIDENTS[p.incident]["victim"]), "victim is not a suspect")
		for s in p.statements:
			if s["type"] in ["honest", "fibbing"]:
				t.check(s["x"] != s["by"], "nobody vouches for themselves")
	t.check(made >= 15, "generator succeeds often (%d/30)" % made)


func test_shipped_levels(t) -> void:
	if not FileAccess.file_exists(LEVELS_PATH):
		t.check(false, "missing " + LEVELS_PATH)
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(LEVELS_PATH))
	t.check(data is Array and data.size() >= 8, "8+ levels")
	for d in data:
		var p := FibPuzzle.from_dict(d)
		var sols := p.solutions()
		t.equal(sols.size(), 1, "level %s has one answer" % p.id)
		if sols.size() == 1:
			t.equal(sols[0]["culprit"], p.solution["culprit"], "level %s stored culprit" % p.id)
			t.equal(sols[0]["mask"], FibPuzzle.mask_of(p.solution["liars"]), "level %s stored fibbers" % p.id)
		t.equal(p.statements.size(), p.count(), "level %s: one statement each" % p.id)
