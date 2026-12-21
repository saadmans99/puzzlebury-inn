extends SceneTree
## Bakes the Library levels: number patterns, shape patterns and riddles, mixed and ramped.
## Run: godot --headless --path game -s res://tools/gen_library.gd

const OUT := "res://levels/library.json"
const EASY := ["add", "multiply"]
const MID := ["grow", "alternate", "squares"]
const HARD := ["fib", "add_mul", "double_gap"]

## Riddle indices refer to LibraryGenerator.RIDDLES (short, easy answers first).
const PLAN := [
	{"kind": "numbers", "fams": EASY, "n": 5, "middle": false,
		"tip": "What comes next? Tap the right answer. Careful: a wrong guess costs a star, like a hint."},
	{"kind": "riddle", "index": 1, "decoys": 2, "tip": "Solve the riddle: tap letters to spell the answer. Tap a placed letter to take it back."},
	{"kind": "shapes", "varying": 1, "tip": "Shapes follow patterns too. What fills the gap?"},
	{"kind": "numbers", "fams": EASY, "n": 5, "middle": false},
	{"kind": "riddle", "index": 28, "decoys": 2},
	{"kind": "shapes", "varying": 1},
	{"kind": "numbers", "fams": ["grow", "multiply"], "n": 5, "middle": false},
	{"kind": "riddle", "index": 7, "decoys": 3},
	{"kind": "shapes", "varying": 2},
	{"kind": "numbers", "fams": MID, "n": 6, "middle": true, "tip": "The gap can be in the middle now."},
	{"kind": "riddle", "index": 22, "decoys": 3},
	{"kind": "shapes", "varying": 2},
	{"kind": "numbers", "fams": MID, "n": 6, "middle": true},
	{"kind": "riddle", "index": 27, "decoys": 3},
	{"kind": "shapes", "varying": 2},
	{"kind": "numbers", "fams": ["squares", "alternate", "fib"], "n": 6, "middle": true},
	{"kind": "riddle", "index": 29, "decoys": 4},
	{"kind": "shapes", "varying": 3},
	{"kind": "numbers", "fams": HARD, "n": 6, "middle": true},
	{"kind": "riddle", "index": 14, "decoys": 4},
	{"kind": "shapes", "varying": 3},
	{"kind": "numbers", "fams": HARD, "n": 7, "middle": true},
	{"kind": "riddle", "index": 18, "decoys": 4},
	{"kind": "numbers", "fams": ["double_gap"], "n": 7, "middle": true},
]


func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	var levels := []
	for i in PLAN.size():
		var pl: Dictionary = PLAN[i]
		var d := {}
		for seed in 50:
			rng.seed = hash([i, seed, "lib2"])
			match pl["kind"]:
				"numbers": d = LibraryGenerator.numbers_level(pl["fams"], pl["n"], pl["middle"], rng)
				"shapes": d = LibraryGenerator.shapes_level(pl["varying"], 6, rng)
				"riddle": d = LibraryGenerator.riddle_level(pl["index"], pl["decoys"], rng)
			if not d.is_empty():
				break
		if d.is_empty():
			printerr("Level %d: nothing found" % (i + 1))
			quit(1)
			return
		d["id"] = "b%02d" % (i + 1)
		if pl.has("tip"):
			d["tip"] = pl["tip"]
		levels.append(d)
		match d["kind"]:
			"riddle": print("b%02d riddle: %s -> %s" % [i + 1, d["q"], d["a"]])
			"numbers": print("b%02d numbers (%s): %s  blank@%d  options %s" % [i + 1, d["family"], str(d["terms"]), d["blank"], str(d["options"])])
			"shapes": print("b%02d %s: %s" % [i + 1, d["family"], d["explain"]])
	var tmp := OUT + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	f.store_string(JSON.stringify(levels, "\t"))
	f.close()
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(OUT)) != OK:
		printerr("rename failed")
		quit(1)
		return
	print("Wrote %d levels to %s" % [levels.size(), OUT])
	quit(0)
