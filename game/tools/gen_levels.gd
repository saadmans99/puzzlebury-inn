extends SceneTree
## Offline level baking for the seating puzzle.
## Run:      godot --headless --path game -s res://tools/gen_levels.gd
## Explore:  ... -s res://tools/gen_levels.gd -- --explore   (print difficulty spread, write nothing)
## Writes res://levels/seating.json (temp file + rename, so a crash never leaves half a file).
##
## Difficulty = SeatingLogic.grade score (sum of reasoning steps, a "what-if" costs 10).
## Each level picks the candidate closest to its target score within its what-if range,
## and never easier than the level before.

const OUT := "res://levels/seating.json"

const T1 := ["tag", "next", "apart"]
const T2 := ["tag", "not_tag", "next", "apart"]
const T3 := ["tag", "not_tag", "next", "apart", "alone"]
const T4 := ["tag", "not_tag", "next", "apart", "alone", "across"]
const T5 := ["tag", "not_tag", "next", "apart", "alone", "across", "apart_trait", "next_trait"]
const T6 := ["tag", "not_tag", "next", "apart", "alone", "across", "apart_trait", "next_trait",
	"not_across", "same_side", "other_side"]
const T7 := ["tag", "not_tag", "next", "apart", "alone", "across", "apart_trait", "next_trait",
	"not_across", "same_side", "other_side", "near", "either"]
const ALL := ["tag", "not_tag", "next", "apart", "alone", "across", "apart_trait", "next_trait",
	"not_across", "same_side", "other_side", "near", "either", "between", "crowd", "across_trait"]

const TARGETS := [
	{"layout": {"cols": 3, "rows": 1, "windows": [0]}, "guests": 3, "types": T1, "max_solutions": 2,
		"trials": [0, 0], "target": 5, "seeds": 40, "min_rules": 2, "min_trait": 0,
		"tip": "Drag each guest onto a stool. Make every wish come true!"},
	{"layout": {"cols": 4, "rows": 1, "windows": [1, 2], "fire": "right"}, "guests": 4, "types": T2, "max_solutions": 2,
		"trials": [0, 0], "target": 8, "seeds": 40, "min_rules": 3, "min_trait": 0,
		"tip": "\"Next to\" means side by side."},
	{"layout": {"cols": 5, "rows": 1, "windows": [0, 1], "fire": "right"}, "guests": 4, "types": T3, "max_solutions": 2,
		"trials": [0, 0], "target": 10, "seeds": 40, "min_rules": 4, "min_trait": 0,
		"tip": "More stools than guests, so one stays empty."},
	{"layout": {"cols": 2, "rows": 2, "windows": [0], "fire": "right"}, "guests": 4, "types": T4, "max_solutions": 2,
		"trials": [0, 0], "target": 11, "seeds": 40, "min_rules": 3, "min_trait": 0,
		"tip": "\"Across\" means facing each other over the table."},
	{"layout": {"cols": 3, "rows": 2, "windows": [0, 2], "fire": "left"}, "guests": 5, "types": T4, "max_solutions": 2,
		"trials": [0, 0], "target": 13, "seeds": 50, "min_rules": 4, "min_trait": 0},
	{"layout": {"cols": 3, "rows": 2, "windows": [1], "fire": "left"}, "guests": 5, "types": T5, "max_solutions": 2,
		"trials": [0, 0], "target": 16, "seeds": 60, "min_rules": 5, "min_trait": 1,
		"tip": "Guests have traits like loud or smelly. Some wishes are about them!"},
	{"layout": {"cols": 3, "rows": 2, "windows": [1], "fire": "right", "lamps": [0]}, "guests": 6, "types": T6, "max_solutions": 2,
		"trials": [0, 0], "target": 19, "seeds": 80, "min_rules": 5, "min_trait": 1,
		"tip": "A lamp lights its whole column. The near side faces the window."},
	{"layout": {"cols": 3, "rows": 2, "windows": [0, 1], "fire": "left", "lamps": [2]}, "guests": 6, "types": T6, "max_solutions": 2,
		"trials": [0, 0], "target": 22, "seeds": 80, "min_rules": 5, "min_trait": 1},
	{"layout": {"cols": 4, "rows": 2, "windows": [1, 2], "fire": "left", "plants": [[3, 1]]}, "guests": 6, "types": T7, "max_solutions": 2,
		"trials": [0, 0], "target": 25, "seeds": 100, "min_rules": 6, "min_trait": 1, "require_tag": "plant",
		"tip": "Some guests care about the potted plant. It stands beside one stool only."},
	{"layout": {"cols": 4, "rows": 2, "windows": [2, 3], "fire": "right", "lamps": [1], "plants": [[0, 0]]}, "guests": 6, "types": T7, "max_solutions": 2,
		"trials": [0, 0], "target": 29, "seeds": 100, "min_rules": 6, "min_trait": 2, "require_tag": "plant"},
	{"layout": {"cols": 4, "rows": 2, "windows": [0, 3], "fire": "right", "lamps": [1]}, "guests": 7, "types": ALL, "max_solutions": 2,
		"trials": [0, 0], "target": 33, "seeds": 120, "min_rules": 6, "min_trait": 2},
	{"layout": {"cols": 4, "rows": 2, "windows": [1, 2], "fire": "left", "lamps": [2]}, "guests": 7, "types": ALL, "max_solutions": 2,
		"trials": [0, 1], "target": 37, "seeds": 120, "min_rules": 7, "min_trait": 2},
	{"layout": {"cols": 4, "rows": 2, "windows": [1, 2], "fire": "left", "lamps": [2], "plants": [[0, 1]]}, "guests": 7, "types": ALL, "max_solutions": 2,
		"trials": [0, 1], "target": 41, "seeds": 120, "min_rules": 7, "min_trait": 2, "require_tag": "plant"},
	{"layout": {"cols": 5, "rows": 2, "windows": [1, 3], "fire": "right", "lamps": [2]}, "guests": 7, "types": ALL, "max_solutions": 2,
		"trials": [0, 1], "target": 45, "seeds": 120, "min_rules": 7, "min_trait": 2},
	{"layout": {"cols": 5, "rows": 2, "windows": [0, 2, 4], "fire": "left", "lamps": [1, 3], "plants": [[4, 1]]}, "guests": 8, "types": ALL, "max_solutions": 2,
		"trials": [0, 1], "target": 49, "seeds": 120, "min_rules": 8, "min_trait": 3, "require_tag": "plant"},
	{"layout": {"cols": 5, "rows": 2, "windows": [1, 3], "fire": "right", "lamps": [0, 4]}, "guests": 8, "types": ALL, "max_solutions": 2,
		"trials": [0, 1], "target": 53, "seeds": 120, "min_rules": 8, "min_trait": 3},
	{"layout": {"cols": 5, "rows": 2, "windows": [0, 4], "fire": "left", "lamps": [2], "plants": [[2, 0]]}, "guests": 8, "types": ALL, "max_solutions": 1,
		"trials": [1, 1], "target": 57, "seeds": 150, "min_rules": 8, "min_trait": 3},
	{"layout": {"cols": 5, "rows": 2, "windows": [1, 2, 3], "fire": "right", "lamps": [1, 3]}, "guests": 8, "types": ALL, "max_solutions": 2,
		"trials": [1, 2], "target": 61, "seeds": 150, "min_rules": 8, "min_trait": 3},
	{"layout": {"cols": 5, "rows": 2, "windows": [1, 3], "fire": "left", "lamps": [0, 4], "plants": [[3, 1]]}, "guests": 8, "types": ALL, "max_solutions": 1,
		"trials": [1, 2], "target": 66, "seeds": 150, "min_rules": 8, "min_trait": 3, "require_tag": "plant"},
	{"layout": {"cols": 5, "rows": 2, "windows": [0, 2, 4], "fire": "right", "lamps": [2]}, "guests": 9, "types": ALL, "max_solutions": 2,
		"trials": [1, 2], "target": 71, "seeds": 150, "min_rules": 9, "min_trait": 3},
	{"layout": {"cols": 5, "rows": 2, "windows": [1, 3], "fire": "right", "lamps": [0, 4], "plants": [[2, 0]]}, "guests": 9, "types": ALL, "max_solutions": 1,
		"trials": [1, 2], "target": 76, "seeds": 150, "min_rules": 9, "min_trait": 3},
	{"layout": {"cols": 5, "rows": 2, "windows": [0, 3], "fire": "left", "lamps": [1, 4], "plants": [[4, 0]]}, "guests": 9, "types": ALL, "max_solutions": 1,
		"trials": [2, 3], "target": 82, "seeds": 150, "min_rules": 9, "min_trait": 3, "require_tag": "plant"},
	{"layout": {"cols": 5, "rows": 2, "windows": [1, 3], "fire": "left", "lamps": [2]}, "guests": 9, "types": ALL, "max_solutions": 1,
		"trials": [2, 3], "target": 88, "seeds": 150, "min_rules": 9, "min_trait": 3},
	{"layout": {"cols": 5, "rows": 2, "windows": [0, 2, 4], "fire": "right", "lamps": [1, 3], "plants": [[0, 1]]}, "guests": 9, "types": ALL, "max_solutions": 1,
		"trials": [2, 3], "target": 95, "seeds": 150, "min_rules": 9, "min_trait": 3},
]


func _initialize() -> void:
	var explore := OS.get_cmdline_user_args().has("--explore")
	var levels := []
	var rng := RandomNumberGenerator.new()
	var prev_score := 0
	for i in TARGETS.size():
		var target: Dictionary = TARGETS[i]
		var t0 := Time.get_ticks_msec()
		var found := []
		for seed in target["seeds"]:
			rng.seed = hash([i, seed, "v3"])
			var d := SeatingGenerator.generate(target["layout"], target["guests"], rng, {
				"types": target["types"], "max_solutions": target["max_solutions"],
				"max_trials": target["trials"][1], "min_rules": target.get("min_rules", 0), "min_trait": target.get("min_trait", 0),
				"require_tag": target.get("require_tag", "")})
			if not d.is_empty() and d["stats"]["trials"] >= target["trials"][0]:
				found.append(d)
		var secs := (Time.get_ticks_msec() - t0) / 1000.0
		if found.is_empty():
			printerr("Level %d: no puzzle found (%.1fs)" % [i + 1, secs])
			if not explore:
				quit(1)
				return
			continue
		var scores := found.map(func(d): return d["stats"]["score"])
		scores.sort()
		if explore:
			print("Level %2d: %d candidates in %.1fs, score min %d / median %d / max %d" % [
				i + 1, found.size(), secs, scores[0], scores[scores.size() / 2], scores[-1]])
			continue
		var chosen := _pick(found, target["target"], prev_score)
		prev_score = chosen["stats"]["score"]
		chosen["id"] = "s%02d" % (i + 1)
		if target.has("tip"):
			chosen["tip"] = target["tip"]
		var st: Dictionary = chosen["stats"]
		print("Level %2d: %d guests, %2d wishes, score %3d, what-ifs %d, valid seatings %d  (%d candidates, %.1fs)" % [
			i + 1, target["guests"], st["rules"], st["score"], st["trials"], st["solutions"], found.size(), secs])
		chosen.erase("stats")
		levels.append(chosen)
	if explore:
		quit(0)
		return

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


## Closest to the target score, not easier than the previous level when possible.
func _pick(found: Array, target_score: int, prev_score: int) -> Dictionary:
	var harder := found.filter(func(d): return d["stats"]["score"] >= prev_score)
	var pool := harder if not harder.is_empty() else found
	pool.sort_custom(func(a, b): return absi(a["stats"]["score"] - target_score) < absi(b["stats"]["score"] - target_score))
	return pool[0]
