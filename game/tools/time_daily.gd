extends SceneTree
## QA: how long the on-device daily generator takes per room, over 30 dates (desktop timing).
## Run: godot --headless --path game -s res://tools/time_daily.gd

func _initialize() -> void:
	# Loaded at run time: autoloads (Game) aren't known yet when a -s script compiles.
	var daily: GDScript = load("res://scripts/core/daily.gd")
	var worst := {}
	var total := {}
	var fallbacks := {}
	for type in ["seating", "fibbing", "lock", "library"]:
		worst[type] = 0
		total[type] = 0
		fallbacks[type] = 0
		for day in 30:
			var date := Time.get_date_string_from_unix_time(1797811200 + day * 86400)
			var t0 := Time.get_ticks_usec()
			var rng := RandomNumberGenerator.new()
			var made := false
			for attempt in 40:
				rng.seed = hash(date) + attempt * 7919
				if not daily._try(type, rng).is_empty():
					made = true
					break
			var ms := (Time.get_ticks_usec() - t0) / 1000
			worst[type] = maxi(worst[type], ms)
			total[type] += ms
			if not made:
				fallbacks[type] += 1
		print("%-8s avg %4d ms  worst %4d ms  fallbacks %d/30" % [type, total[type] / 30, worst[type], fallbacks[type]])
	quit(0)
