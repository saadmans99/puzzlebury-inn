extends RefCounted
## Daily puzzle: every room can generate a puzzle from a date seed, and it's the same for the same seed.


func test_each_room_generates(t) -> void:
	var rng := RandomNumberGenerator.new()
	for type in ["seating", "fibbing", "lock", "library"]:
		var made := false
		for attempt in 40:
			rng.seed = hash("2026-12-21") + attempt * 7919
			if not Daily._try(type, rng).is_empty():
				made = true
				break
		t.check(made, "daily %s generates within 40 attempts" % type)


func test_same_seed_same_puzzle(t) -> void:
	var a := RandomNumberGenerator.new()
	var b := RandomNumberGenerator.new()
	a.seed = 12345
	b.seed = 12345
	t.equal(JSON.stringify(Daily._try("lock", a)), JSON.stringify(Daily._try("lock", b)), "deterministic")
