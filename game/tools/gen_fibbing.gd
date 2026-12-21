extends SceneTree
## Bakes "Who's fibbing?" levels (the Lobby).
## Run:      godot --headless --path game -s res://tools/gen_fibbing.gd
## Explore:  ... -- --explore    (print difficulty spread only)

const OUT := "res://levels/fibbing.json"

const T1 := ["did", "not"]
const T2 := ["did", "not", "either"]
const T3 := ["did", "not", "either", "trait", "not_trait"]
const T4 := ["did", "not", "either", "trait", "not_trait", "honest", "fibbing"]
const T5 := ["did", "not", "either", "trait", "not_trait", "honest", "fibbing", "near", "far"]
const ALL := ["did", "not", "either", "trait", "not_trait", "honest", "fibbing", "near", "far", "count"]

const TARGETS := [
	{"n": 3, "liars": 1, "culprit_lies": true, "types": T1, "target": 17,
		"tip": "Tap a suspect to mark them truthful or fibbing. Drag the magnifier onto whoever did it!"},
	{"n": 4, "liars": 1, "culprit_lies": true, "types": T1, "target": 22},
	{"n": 4, "liars": 1, "culprit_lies": true, "types": T2, "target": 26},
	{"n": 4, "liars": 1, "culprit_lies": false, "types": T2, "target": 28,
		"tip": "One guest is fibbing, but it might not be the culprit!"},
	{"n": 4, "liars": 1, "culprit_lies": false, "types": T3, "target": 31, "require": ["trait", "not_trait"],
		"tip": "Some statements are about traits. Check who's loud, smelly, spooky..."},
	{"n": 5, "liars": 1, "culprit_lies": false, "types": T3, "target": 35},
	{"n": 5, "liars": 1, "culprit_lies": false, "types": T4, "target": 39, "require": ["honest", "fibbing"],
		"tip": "\"X is telling the truth\" or \"X is fibbing\": if the speaker is honest, believe them about X. If the speaker fibs, the opposite is true."},
	{"n": 5, "liars": 1, "culprit_lies": false, "types": T4, "target": 43},
	{"n": 5, "liars": 2, "culprit_lies": false, "types": T5, "target": 46, "require": ["near", "far"],
		"tip": "Where they stand matters now: \"next to me\" means right beside them in the line."},
	{"n": 5, "liars": 2, "culprit_lies": false, "types": T5, "target": 51},
	{"n": 6, "liars": 2, "culprit_lies": false, "types": T5, "target": 56},
	{"n": 6, "liars": 2, "culprit_lies": true, "types": T5, "target": 62},
	{"n": 6, "liars": 3, "culprit_lies": false, "types": T5, "target": 70},
	{"n": 6, "liars": 3, "culprit_lies": false, "types": T5, "target": 82},
	{"n": 6, "liars": -1, "culprit_lies": false, "types": ALL, "target": 95, "require": ["count"],
		"tip": "Nobody knows how many are fibbing this time. Listen carefully!"},
	{"n": 6, "liars": -1, "culprit_lies": false, "types": ALL, "target": 110},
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
		for seed in 240:
			rng.seed = hash([i, seed, "fib2"])
			var d := FibGenerator.generate(tg["n"], rng, {"types": tg["types"], "liars": tg["liars"], "culprit_lies": tg["culprit_lies"]})
			if d.is_empty():
				continue
			# A level whose tip introduces a statement type must actually use it.
			var need: Array = tg.get("require", [])
			if need.is_empty() or d["statements"].any(func(s): return need.has(s["type"])):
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
		# Prefer incidents not used yet, then not easier than the previous level.
		var fresh := found.filter(func(d): return not used.has(d["incident"]))
		if not fresh.is_empty():
			found = fresh
		var pool := found.filter(func(d): return d["stats"]["score"] >= prev)
		if pool.is_empty():
			pool = found
		pool.sort_custom(func(a, b): return absi(a["stats"]["score"] - tg["target"]) < absi(b["stats"]["score"] - tg["target"]))
		var chosen: Dictionary = pool[0]
		prev = chosen["stats"]["score"]
		used.append(chosen["incident"])
		chosen["id"] = "f%02d" % (i + 1)
		if tg.has("tip"):
			chosen["tip"] = tg["tip"]
		print("Level %d: %d suspects, score %d, what-ifs %d (%d candidates)" % [i + 1, tg["n"], chosen["stats"]["score"], chosen["stats"]["splits"], found.size()])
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
		var p := FibPuzzle.from_dict(d)
		print("\n== %s  %s  [%s]" % [p.id, FibPuzzle.INCIDENTS[p.incident]["text"], p.rule_text()])
		for s in p.statements:
			print("   %s: \"%s\"" % [Cast.display_name(p.suspects[s["by"]]), p.statement_text(s)])
		var fibs := []
		for i in p.solution["liars"]:
			fibs.append(Cast.display_name(p.suspects[i]))
		print("   -> %s did it; fibbing: %s" % [Cast.display_name(p.suspects[p.solution["culprit"]]), ", ".join(fibs)])
	print("Wrote %d levels to %s" % [levels.size(), OUT])
	quit(0)
