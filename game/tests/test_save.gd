extends RefCounted
## Save file robustness: a broken or old save never crashes the game or loses settings.
## Uses its own file (save_path), never the real save.

const PATH := "user://qa_save_test.json"


func _game() -> Node:
	var g: Node = load("res://scripts/core/game.gd").new()
	g.save_path = PATH
	return g


func _write(text: String) -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func test_garbage_and_wrong_types(t) -> void:
	for text in ["", "{not json", "[1, 2, 3]", "null", "{\"version\": 3, \"stars\": [1, 2], \"settings\": \"loud\", \"daily\": 5}"]:
		_write(text)
		var g := _game()
		g._load()
		t.check(g._save["stars"] is Dictionary, "stars stay a dictionary after loading '%s'" % text)
		t.check(g._save.get("settings", {}) is Dictionary and g._save.get("daily", {}) is Dictionary, "settings/daily stay dictionaries ('%s')" % text)
		t.equal(g.total_stars(), 0, "no stars from '%s'" % text)
		t.check(g.sound_on() and g.haptics_on(), "defaults after '%s'" % text)
		g.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


func test_old_version_keeps_settings_and_daily(t) -> void:
	_write(JSON.stringify({"version": 2, "stars": {"s01": 3, "s02": 2}, "settings": {"sound": false, "music": false},
		"daily": {"2026-12-20": 3}}))
	var g := _game()
	g._load()
	t.equal(g.total_stars(), 0, "old stars dropped (they belonged to other puzzles)")
	t.check(not g.sound_on() and not g.music_on(), "settings carried over")
	t.check(g._save["daily"].has("2026-12-20"), "daily results carried over")
	t.equal(int(g._save["version"]), g.SAVE_VERSION, "save upgraded")
	g.free()
	# And the upgraded file loads as-is next time.
	var g2 := _game()
	g2._load()
	t.check(not g2.sound_on() and g2._save["daily"].has("2026-12-20"), "upgraded file reloads")
	g2.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


func test_write_read_round_trip(t) -> void:
	var g := _game()
	g._save = {"version": g.SAVE_VERSION, "stars": {"s01": 3, "f02": 1}, "settings": {"haptics": false}, "daily": {}}
	g._write_save()
	t.check(not FileAccess.file_exists(PATH + ".tmp"), "no temp file left behind")
	var g2 := _game()
	g2._load()
	t.equal(g2.total_stars(), 4)
	t.check(not g2.haptics_on(), "setting survived")
	g.free()
	g2.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
