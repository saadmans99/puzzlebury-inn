extends SceneTree
## Bakes "Crack the code" levels (the Safe).
## Run:      godot --headless --path game -s res://tools/gen_lock.gd
## Explore:  ... -- --explore

const OUT := "res://levels/lock.json"

const NUM1 := ["guess", "sum", "even", "has", "lacks"]
const NUM2 := ["guess", "sum", "even", "has", "lacks", "bigger", "odd", "even_at", "rising", "falling", "double"]

const TARGETS := [
	{"digits": 3, "types": ["guess"], "need_nothing": true, "min": 4, "max": 6, "target": 24,
		"tip": "Find the 3-digit code: roll the dials, then press Try. Tap digits on the notepad to cross them out."},
	{"digits": 3, "types": ["guess"], "need_nothing": true, "min": 3, "max": 5, "target": 28},
	{"digits": 3, "types": ["guess"], "need_nothing": true, "min": 3, "max": 5, "target": 32},
	{"digits": 3, "types": ["guess"], "need_nothing": false, "min": 3, "max": 5, "target": 36},
	{"digits": 3, "types": NUM1, "need_nothing": false, "min": 3, "max": 6, "facts": 1, "target": 40,
		"tip": "Some clues are about the numbers themselves, like what they add up to."},
	{"digits": 3, "types": NUM1, "need_nothing": false, "min": 3, "max": 6, "facts": 1, "target": 43},
	{"digits": 3, "types": NUM2, "need_nothing": false, "min": 3, "max": 6, "facts": 2, "target": 46},
	{"digits": 3, "types": NUM2, "need_nothing": false, "min": 3, "max": 6, "facts": 2, "target": 50},
	{"digits": 4, "types": ["guess"], "need_nothing": true, "min": 4, "max": 7, "target": 54,
		"tip": "Four digits now! Every digit is still different."},
	{"digits": 4, "types": ["guess"], "need_nothing": true, "min": 4, "max": 7, "target": 58},
	{"digits": 4, "types": ["guess"], "need_nothing": false, "min": 4, "max": 7, "target": 62},
	{"digits": 4, "types": NUM1, "need_nothing": false, "min": 4, "max": 7, "facts": 1, "target": 66},
	{"digits": 4, "types": NUM1, "need_nothing": false, "min": 4, "max": 7, "facts": 1, "target": 70},
	{"digits": 4, "types": NUM2, "need_nothing": false, "min": 4, "max": 8, "facts": 2, "target": 75},
	{"digits": 4, "types": NUM2, "need_nothing": false, "min": 4, "max": 8, "facts": 2, "target": 80},
	{"digits": 4, "types": NUM2, "need_nothing": false, "min": 4, "max": 8, "facts": 2, "target": 86},
]


func _initialize() -> void:
	var explore := OS.get_cmdline_user_args().has("--explore")
	var levels := []
	var rng := RandomNumberGenerator.new()
	var prev := 0
	var used := []
	for i in TARGETS.size():
		var tg: Dictionary = TARGETS[i]
		var found := []
		for seed in 120:
			rng.seed = hash([i, seed, "lock2"])
			var d := LockGenerator.generate(tg["digits"], rng, {"types": tg["types"], "need_nothing": tg["need_nothing"],
				"min_clues": tg["min"], "max_clues": tg["max"], "min_facts": tg.get("facts", 0)})
			if not d.is_empty():
				found.append(d)
		if found.is_empty():
			printerr("Level %d: nothing found" % (i + 1))
			quit(1)
			return
		var scores := found.map(func(d): return d["stats"]["score"])
		scores.sort()
		if explore:
			print("Level %d: %d candidates, score %d / %d / %d" % [i + 1, found.size(), scores[0], scores[scores.size() / 2], scores[-1]])
			continue
		var fresh := found.filter(func(d): return not used.has(d["owner"]))
		if not fresh.is_empty():
			found = fresh
		var pool := found.filter(func(d): return d["stats"]["score"] >= prev)
		if pool.is_empty():
			pool = found
		pool.sort_custom(func(a, b): return absi(a["stats"]["score"] - tg["target"]) < absi(b["stats"]["score"] - tg["target"]))
		var chosen: Dictionary = pool[0]
		prev = chosen["stats"]["score"]
		used.append(chosen["owner"])
		chosen["id"] = "l%02d" % (i + 1)
		if tg.has("tip"):
			chosen["tip"] = tg["tip"]
		print("Level %d: %d digits, %d clues, score %d (%d candidates)" % [i + 1, tg["digits"], chosen["clues"].size(), chosen["stats"]["score"], found.size()])
		chosen.erase("stats")
		levels.append(chosen)
	if explore:
		quit(0)
		return
	var tmp := OUT + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	f.store_string(JSON.stringify(levels, "\t"))
	f.close()
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(OUT)) != OK:
		printerr("rename failed")
		quit(1)
		return
	for d in levels:
		var p := LockPuzzle.from_dict(d)
		print("\n== %s  %s" % [p.id, p.title()])
		for c in p.clues:
			var g := ""
			if c["type"] == "guess":
				g = " ".join(Array(c["g"]).map(func(v): return str(v))) + "  "
			print("   %s%s" % [g, p.clue_text(c)])
		print("   -> " + "".join(Array(p.solution).map(func(v): return str(v))))
	print("Wrote %d levels to %s" % [levels.size(), OUT])
	quit(0)
