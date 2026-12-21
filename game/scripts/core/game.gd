extends Node
## Autoload: level packs per room, saved progress, scene changes with a fade,
## Android back button, haptics.
##
## Debug command-line args (after `--`):
##   --type=seating|fibbing|lock   which room (default seating)
##   --level=N       open level N directly
##   --solve         auto-solve (to see the win screen)
##   --hint=N        press the hint button N times
##   --shot=PATH     save a screenshot after ~1.5 s (--wait=S to change) and quit
##   --bot           play the whole game with the QA bot (tests/qa_bot.gd; wipes the desktop save)

const SAVE_PATH := "user://save.json"
const SAVE_VERSION := 3   # bump when level ids change meaning (old stars are dropped). 3: Phase 5 level packs
const MENU_SCENE := "res://scenes/shell/menu.tscn"

## One entry per puzzle type ("room" of the inn).
const ROOMS := {
	"seating": {"name": "Dining Room", "blurb": "Seat every guest happily", "file": "res://levels/seating.json",
		"scene": "res://scenes/puzzles/seating.tscn"},
	"fibbing": {"name": "Lobby", "blurb": "Who's fibbing? Who did it?", "file": "res://levels/fibbing.json",
		"scene": "res://scenes/puzzles/fibbing.tscn"},
	"lock": {"name": "Safe", "blurb": "Crack the code", "file": "res://levels/lock.json",
		"scene": "res://scenes/puzzles/lock.tscn"},
	"library": {"name": "Library", "blurb": "Spot the pattern, solve the riddle", "file": "res://levels/library.json",
		"scene": "res://scenes/puzzles/library.tscn"},
}

var save_path := SAVE_PATH # tests point this at a scratch file
var packs := {}            # type -> Array of level dictionaries
var current_type := "seating"
var current := 0
var debug_args := {}

var _save := {"version": SAVE_VERSION, "stars": {}}
var _fade: ColorRect
var _busy := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().quit_on_go_back = false
	for type in ROOMS:
		var path: String = ROOMS[type]["file"]
		packs[type] = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else []
	_load()

	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(Palette.BG, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade)

	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		debug_args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if debug_args.has("demo_stars"):   # store screenshots: a menu with some progress (never saved)
		for type in ROOMS:
			for i in mini(int(debug_args["demo_stars"]), pack(type).size()):
				_save["stars"][level_id(type, i)] = 3 if i % 4 != 3 else 2
	if debug_args.has("type"):
		current_type = debug_args["type"]
	if debug_args.has("level"):
		current = clampi(int(debug_args["level"]) - 1, 0, maxi(0, pack().size() - 1))
		get_tree().change_scene_to_file.call_deferred(ROOMS[current_type]["scene"])
	if debug_args.has("daily"):
		start_daily.call_deferred()
	if debug_args.has("shot"):
		get_tree().create_timer(float(debug_args.get("wait", "1.5"))).timeout.connect(_debug_shot)
	if debug_args.has("bot") and ResourceLoader.exists("res://tests/qa_bot.gd"):   # desktop QA only (tests/ isn't exported)
		add_child(load("res://tests/qa_bot.gd").new())
	if debug_args.has("tool") and str(debug_args["tool"]).begins_with("res://tools/") and ResourceLoader.exists(debug_args["tool"]):
		add_child(load(debug_args["tool"]).new())   # desktop art/QA tools that need the running game


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			var scene := get_tree().current_scene
			if scene and scene.has_method("on_back"):
				scene.on_back()
			else:
				get_tree().quit()
		NOTIFICATION_APPLICATION_PAUSED:
			Sfx.set_paused(true)    # phone locked / app switched: no music in the background
		NOTIFICATION_APPLICATION_RESUMED:
			Sfx.set_paused(false)


# --- Levels & progress -----------------------------------------------------------

func pack(type := "") -> Array:
	return packs.get(type if type != "" else current_type, [])


func level_data() -> Dictionary:
	return daily_level if is_daily else pack()[current]


func room_name(type := "") -> String:
	return ROOMS[type if type != "" else current_type]["name"]


func level_id(type: String, i: int) -> String:
	return str(pack(type)[i]["id"])


func stars(type: String, i: int) -> int:
	return int(_save["stars"].get(level_id(type, i), 0))


func is_unlocked(type: String, i: int) -> bool:
	return i == 0 or stars(type, i - 1) > 0


func record_result(s: int) -> void:
	if is_daily:
		var daily: Dictionary = _save.get("daily", {})
		daily[today()] = maxi(s, int(daily.get(today(), 0)))
		_save["daily"] = daily
		_write_save()
		return
	var id := level_id(current_type, current)
	if s > int(_save["stars"].get(id, 0)):
		_save["stars"][id] = s
		_write_save()


func has_next() -> bool:
	return not is_daily and current + 1 < pack().size()


# --- Floors of the inn -------------------------------------------------------------

## Ground floor first. A floor opens once the player has collected `stars` in total.
const FLOORS := [
	{"name": "Ground floor", "rooms": ["fibbing", "seating"], "stars": 0},
	{"name": "First floor", "rooms": ["library", "lock"], "stars": 12},
]


func total_stars() -> int:
	var n := 0
	for v in _save["stars"].values():
		n += int(v)
	return n


func room_stars(type: String) -> int:
	var n := 0
	for i in pack(type).size():
		n += stars(type, i)
	return n


func floor_unlocked(f: int) -> bool:
	return total_stars() >= int(FLOORS[f]["stars"])


# --- Daily puzzle --------------------------------------------------------------------

var is_daily := false
var daily_level := {}


## The player's local calendar date. Everything daily (room, puzzle, streak) follows it, so the
## puzzle changes at the player's midnight, not at UTC midnight (QA: in UTC+6 the room switched
## at 6 a.m. and the streak read 0 right after solving).
func today() -> String:
	return Time.get_date_string_from_system()


## Day number of a "YYYY-MM-DD" date (days since 1970-01-01).
static func day_number(date: String) -> int:
	return int(Time.get_unix_time_from_datetime_string(date) / 86400)


## Each day picks a room in turn and generates a fresh puzzle from the date.
func daily_type() -> String:
	var rooms := ROOMS.keys()
	return rooms[posmod(day_number(today()), rooms.size())]


func daily_done() -> bool:
	return _save.get("daily", {}).has(today())


## Days in a row with a solved daily puzzle (ending today or yesterday).
func daily_streak() -> int:
	var done: Dictionary = _save.get("daily", {})
	var day := day_number(today())
	if not done.has(today()):
		day -= 1
	var n := 0
	while done.has(Time.get_date_string_from_unix_time((day - n) * 86400)):
		n += 1
	return n


func start_daily() -> void:
	current_type = daily_type()
	current = 0
	daily_level = Daily.make(current_type, hash(today()))
	is_daily = true
	_change(ROOMS[current_type]["scene"])


# --- Settings ------------------------------------------------------------------------

func haptics_on() -> bool:
	return _setting("haptics")


func set_haptics(on: bool) -> void:
	_set_setting("haptics", on)


func sound_on() -> bool:
	return _setting("sound")


func set_sound(on: bool) -> void:
	_set_setting("sound", on)


func music_on() -> bool:
	return _setting("music")


func set_music(on: bool) -> void:
	_set_setting("music", on)
	Sfx.update_music()


## On/off settings; everything is on until switched off.
func _setting(key: String) -> bool:
	return bool(_save.get("settings", {}).get(key, true))


func _set_setting(key: String, on: bool) -> void:
	var st: Dictionary = _save.get("settings", {})
	st[key] = on
	_save["settings"] = st
	_write_save()


## Forget all stars and daily results (settings are kept).
func reset_progress() -> void:
	var st: Dictionary = _save.get("settings", {})
	_save = {"version": SAVE_VERSION, "stars": {}, "settings": st}
	_write_save()


func _load() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not (data is Dictionary and data.has("stars")):
		return   # unreadable: start fresh rather than crash
	# Anything of the wrong type (hand-edited, damaged) is replaced by an empty one.
	for key in ["stars", "settings", "daily"]:
		if not (data.get(key, {}) is Dictionary):
			data[key] = {}
	if int(data.get("version", 0)) == SAVE_VERSION:
		_save = data
	else:
		# The level packs changed: old stars belong to other puzzles now. Settings and the
		# daily streak still mean the same, so they carry over.
		_save["settings"] = data.get("settings", {})
		_save["daily"] = data.get("daily", {})
		_write_save()


## Write to a temp file, then rename over the old save, so a power cut never leaves half a file.
func _write_save() -> void:
	var tmp := save_path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("Could not write save: %d" % FileAccess.get_open_error())
		return
	f.store_string(JSON.stringify(_save))
	f.close()
	var from := ProjectSettings.globalize_path(tmp)
	var to := ProjectSettings.globalize_path(save_path)
	if DirAccess.rename_absolute(from, to) != OK:
		DirAccess.remove_absolute(to)
		DirAccess.rename_absolute(from, to)


# --- Navigation --------------------------------------------------------------

func goto_menu() -> void:
	is_daily = false
	_change(MENU_SCENE)


func goto_level(type: String, i: int) -> void:
	is_daily = false
	current_type = type
	current = i
	_change(ROOMS[type]["scene"])


func _change(path: String) -> void:
	if _busy:
		return
	_busy = true
	Sfx.play("whoosh")
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.18)
	await tw.finished
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	var tw2 := create_tween()
	tw2.tween_property(_fade, "color:a", 0.0, 0.22)
	await tw2.finished
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false


# --- Feel --------------------------------------------------------------------

func buzz(ms := 12) -> void:
	if OS.has_feature("mobile") and haptics_on():
		Input.vibrate_handheld(ms, 0.5)


func _debug_shot() -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(debug_args["shot"])
	print("screenshot: ", debug_args["shot"])
	get_tree().quit()
