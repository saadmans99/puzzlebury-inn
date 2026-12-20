class_name Daily
extends RefCounted
## Generates the daily puzzle on the device from the date (same puzzle for everyone that day).
## Medium difficulty; falls back to a level from the room's pack if generation keeps failing.


static func make(type: String, seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	for attempt in 40:
		rng.seed = seed + attempt * 7919
		var d := _try(type, rng)
		if not d.is_empty():
			d.erase("stats")
			d["id"] = "daily"
			d["tip"] = ""
			return d
	var pack: Array = Game.pack(type)
	return pack[seed % pack.size()].duplicate(true)


static func _try(type: String, rng: RandomNumberGenerator) -> Dictionary:
	match type:
		"seating":
			var spec := {"cols": 3, "rows": 2, "windows": [0, 2], "fire": "left", "lamps": [1]}
			return SeatingGenerator.generate(spec, 5, rng, {"max_solutions": 2, "max_trials": 1, "min_trait": 1, "min_rules": 5})
		"fibbing":
			return FibGenerator.generate(5, rng, {"liars": rng.randi_range(1, 2),
				"types": ["did", "not", "either", "trait", "not_trait", "honest", "fibbing", "near", "far"]})
		"lock":
			return LockGenerator.generate(3, rng, {"types": ["guess", "sum", "even", "has", "lacks"], "min_facts": 1,
				"min_clues": 3, "max_clues": 6})
		"library":
			match rng.randi_range(0, 2):
				0: return LibraryGenerator.numbers_level(["grow", "alternate", "squares", "fib", "add_mul"], 6, true, rng)
				1: return LibraryGenerator.shapes_level(2, 6, rng)
				_: return LibraryGenerator.riddle_level(rng.randi_range(0, LibraryGenerator.RIDDLES.size() - 1), 3, rng)
	return {}
