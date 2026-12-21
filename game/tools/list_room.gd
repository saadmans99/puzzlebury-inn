extends Node
## QA (desktop): for every level, how much of its card list is out of sight (must be scrolled to)
## at this window shape. Run at both phone shapes:
##   godot --path game --resolution 720x1544 -- --tool=res://tools/list_room.gd
## Prints one line per level that scrolls, then the worst per room.


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await get_tree().create_timer(0.5).timeout
	var worst := {}
	for type in ["seating", "fibbing", "lock", "library"]:
		for i in Game.pack(type).size():
			Game.goto_level(type, i)
			await get_tree().create_timer(0.9).timeout   # scene swap + layout
			var s := get_tree().current_scene
			var bar: ScrollBar = s.cards_scroll.get_v_scroll_bar()
			var hidden := maxf(0.0, bar.max_value - bar.page)
			if hidden > 0.0:
				print("%s %2d: %4d px hidden of %4d (list %d px tall)" % [type, i + 1, hidden, bar.max_value, s.cards_scroll.size.y])
			if hidden > float(worst.get(type, [0, -1.0])[1]):
				worst[type] = [i + 1, hidden]
	print("worst: ", worst)
	get_tree().quit(0)
