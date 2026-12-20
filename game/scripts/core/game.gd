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

const SAVE_PATH := "user://save.json"
const SAVE_VERSION := 2   # bump when level ids change meaning (old stars are dropped)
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
	if debug_args.has("type"):
		current_type = debug_args["type"]
	if debug_args.has("level"):
		current = clampi(int(debug_args["level"]) - 1, 0, maxi(0, pack().size() - 1))
		get_tree().change_scene_to_file.call_deferred(ROOMS[current_type]["scene"])
	if debug_args.has("shot"):
		get_tree().create_timer(float(debug_args.get("wait", "1.5"))).timeout.connect(_debug_shot)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		var scene := get_tree().current_scene
		if scene and scene.has_method("on_back"):
			scene.on_back()
		else:
			get_tree().quit()


# --- Levels & progress -----------------------------------------------------------

func pack(type := "") -> Array:
	return packs.get(type if type != "" else current_type, [])


func level_data() -> Dictionary:
	return pack()[current]


func room_name(type := "") -> String:
	return ROOMS[type if type != "" else current_type]["name"]


func level_id(type: String, i: int) -> String:
	return str(pack(type)[i]["id"])


func stars(type: String, i: int) -> int:
	return int(_save["stars"].get(level_id(type, i), 0))


func is_unlocked(type: String, i: int) -> bool:
	return i == 0 or stars(type, i - 1) > 0


func record_result(s: int) -> void:
	var id := level_id(current_type, current)
	if s > int(_save["stars"].get(id, 0)):
		_save["stars"][id] = s
		_write_save()


func has_next() -> bool:
	return current + 1 < pack().size()


func _load() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if data is Dictionary and data.has("stars") and int(data.get("version", 0)) == SAVE_VERSION:
		_save = data


## Write to a temp file, then rename over the old save, so a power cut never leaves half a file.
func _write_save() -> void:
	var tmp := SAVE_PATH + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("Could not write save: %d" % FileAccess.get_open_error())
		return
	f.store_string(JSON.stringify(_save))
	f.close()
	var from := ProjectSettings.globalize_path(tmp)
	var to := ProjectSettings.globalize_path(SAVE_PATH)
	if DirAccess.rename_absolute(from, to) != OK:
		DirAccess.remove_absolute(to)
		DirAccess.rename_absolute(from, to)


# --- Navigation --------------------------------------------------------------

func goto_menu() -> void:
	_change(MENU_SCENE)


func goto_level(type: String, i: int) -> void:
	current_type = type
	current = i
	_change(ROOMS[type]["scene"])


func _change(path: String) -> void:
	if _busy:
		return
	_busy = true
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
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(ms, 0.5)


func _debug_shot() -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(debug_args["shot"])
	print("screenshot: ", debug_args["shot"])
	get_tree().quit()
