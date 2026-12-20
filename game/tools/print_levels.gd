extends SceneTree
## Prints the baked seating levels as plain sentences (for design review).
## Run: godot --headless --path game -s res://tools/print_levels.gd


func _initialize() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://levels/seating.json"))
	for d in data:
		var p := SeatingPuzzle.from_dict(d)
		var names := []
		for g in p.guests:
			var tr: Array = g["traits"]
			names.append(g["name"] + (" (%s)" % ", ".join(tr) if not tr.is_empty() else ""))
		var grade := SeatingLogic.new(p).grade(3)
		print("\n== %s  %dx%d  score %d, what-ifs %d, valid seatings %d" % [p.id, p.cols, p.rows,
			grade.get("score", -1), grade.get("trials", -1), SeatingLogic.new(p).count_solutions([], 10)])
		print("   guests: " + ", ".join(names))
		for r in p.rules:
			print("   - " + p.rule_text(r) + (" (%s)" % r["why"] if r["why"] != "" else ""))
	quit(0)
