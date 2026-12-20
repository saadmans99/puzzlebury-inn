extends SceneTree
## Offline level baking for the seating puzzle.
## Run: godot --headless --path game -s res://tools/gen_levels.gd
## Writes res://levels/seating.json (temp file + rename, so a crash never leaves half a file).

const OUT := "res://levels/seating.json"
const SEEDS_PER_LEVEL := 60

const BASIC := ["tag", "next", "apart"]
const ALL := ["tag", "not_tag", "next", "apart", "across", "alone"]

## pick: "easy" = fewest wishes, "hard" = most solver work among the larger rule sets.
const TARGETS := [
	{"layout": {"cols": 3, "rows": 1, "windows": [0]}, "guests": 3, "types": BASIC, "pick": "easy",
		"tip": "Drag each guest onto a seat. Make every wish come true!"},
	{"layout": {"cols": 4, "rows": 1, "windows": [1, 2], "fire": "right"}, "guests": 4,
		"types": ["tag", "not_tag", "next", "apart"], "pick": "easy",
		"tip": "\"Next to\" means side by side."},
	{"layout": {"cols": 5, "rows": 1, "windows": [0, 1], "fire": "right"}, "guests": 4,
		"types": ["tag", "not_tag", "next", "apart", "alone"], "pick": "medium",
		"tip": "More seats than guests, so one seat stays empty."},
	{"layout": {"cols": 2, "rows": 2, "windows": [0], "fire": "right"}, "guests": 4,
		"types": ["tag", "not_tag", "next", "apart", "across"], "pick": "easy",
		"tip": "\"Across\" means facing each other over the table."},
	{"layout": {"cols": 3, "rows": 2, "windows": [0, 2], "fire": "left"}, "guests": 5, "types": ALL, "pick": "medium",
		"tip": "Stuck? The bulb gives a small hint."},
	{"layout": {"cols": 3, "rows": 2, "windows": [1], "fire": "right"}, "guests": 6, "types": ALL, "pick": "medium"},
	{"layout": {"cols": 4, "rows": 2, "windows": [1, 2], "fire": "left"}, "guests": 6, "types": ALL, "pick": "hard"},
	{"layout": {"cols": 4, "rows": 2, "windows": [0, 3], "fire": "right"}, "guests": 7, "types": ALL, "pick": "hard"},
]


func _initialize() -> void:
	var levels := []
	var rng := RandomNumberGenerator.new()
	for i in TARGETS.size():
		var target: Dictionary = TARGETS[i]
		var found := []
		for seed in SEEDS_PER_LEVEL:
			rng.seed = hash([i, seed])
			var d := SeatingGenerator.generate(target["layout"], target["guests"], rng, {"types": target["types"]})
			if not d.is_empty():
				found.append(d)
		if found.is_empty():
			printerr("Level %d: no puzzle found" % (i + 1))
			quit(1)
			return
		var chosen := _pick(found, target["pick"])
		chosen["id"] = "s%02d" % (i + 1)
		if target.has("tip"):
			chosen["tip"] = target["tip"]
		var stats: Dictionary = chosen["stats"]
		print("Level %d: %d guests, %d wishes, %d nodes (from %d candidates)" % [
			i + 1, target["guests"], stats["rules"], stats["nodes"], found.size()])
		chosen.erase("stats")
		levels.append(chosen)

	var tmp := OUT + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	f.store_string(JSON.stringify(levels, "\t"))
	f.close()
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(OUT))
	if err != OK:
		printerr("rename failed: %d" % err)
		quit(1)
		return
	print("Wrote %d levels to %s" % [levels.size(), OUT])
	quit(0)


func _pick(found: Array, how: String) -> Dictionary:
	found.sort_custom(func(a, b):
		var ra: int = a["stats"]["rules"]
		var rb: int = b["stats"]["rules"]
		if ra != rb:
			return ra < rb
		return a["stats"]["nodes"] < b["stats"]["nodes"])
	match how:
		"easy":
			return found[0]
		"hard":
			return found[int(found.size() * 0.85)]
	return found[found.size() / 2]
