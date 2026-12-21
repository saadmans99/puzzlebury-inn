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


func test_day_numbers_and_streak(t) -> void:
	var GameScript: GDScript = load("res://scripts/core/game.gd")
	t.equal(GameScript.day_number("1970-01-02"), 1)
	t.equal(GameScript.day_number("2026-12-22") - GameScript.day_number("2026-12-21"), 1)
	var g: Node = GameScript.new()
	var today: int = GameScript.day_number(g.today())
	var key := func(back: int) -> String: return Time.get_date_string_from_unix_time((today - back) * 86400)
	g._save = {"version": 2, "stars": {}, "daily": {key.call(0): 3, key.call(1): 2, key.call(2): 1, key.call(4): 3}}
	t.equal(g.daily_streak(), 3, "today + 2 days before, then a gap")
	g._save["daily"].erase(key.call(0))
	t.equal(g.daily_streak(), 2, "not solved yet today: the streak still counts up to yesterday")
	t.check(not g.daily_done(), "today not done")
	t.equal(g._save["daily"].has(g.today()), false)
	g.free()
