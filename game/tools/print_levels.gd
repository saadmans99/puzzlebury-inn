extends SceneTree
## Prints the baked seating levels as plain sentences (for design review).
## Run: godot --headless --path game -s res://tools/print_levels.gd


func _initialize() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://levels/seating.json"))
	for d in data:
		var p := SeatingPuzzle.from_dict(d)
		var names := []
		for g in p.guests:
			names.append(g["name"])
		print("\n== %s  %dx%d seats, guests: %s" % [p.id, p.cols, p.rows, ", ".join(names)])
		for r in p.rules:
			print("   - " + p.rule_text(r))
		var sol := []
		for g in p.guest_count():
			sol.append("%s@%s%s" % [p.guests[g]["name"], p.seat_cells[p.solution[g]], p.seat_tags[p.solution[g]]])
		print("   solution: " + " ".join(sol))
	quit(0)
