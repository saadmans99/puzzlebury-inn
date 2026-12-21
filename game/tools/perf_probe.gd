extends Node
## Performance probe (desktop): for the heaviest screens, how often the game redraws while
## idle (low_processor_mode should keep this low = battery) and what a frame costs while
## dragging. Run: godot --path game --resolution 720x1544 -- --tool=res://tools/perf_probe.gd
## Writes builds/qa/perf.txt.

var lines: Array[String] = []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await get_tree().create_timer(1.0).timeout
	await _measure("menu", "", -1)
	for pick in [["seating", 23], ["fibbing", 15], ["lock", 15], ["library", 22]]:
		await _measure(pick[0], pick[0], pick[1])
	var report := "\n".join(lines)
	print(report)
	var f := FileAccess.open(ProjectSettings.globalize_path("res://").path_join("../builds/qa/perf.txt").simplify_path(), FileAccess.WRITE)
	if f:
		f.store_string(report + "\n")
	get_tree().quit(0)


func _measure(label: String, type: String, level: int) -> void:
	if type != "":
		Game.goto_level(type, level)
	await get_tree().create_timer(2.5).timeout   # fade in, tip toast settles
	var f0 := Engine.get_frames_drawn()
	var t0 := Time.get_ticks_msec()
	await get_tree().create_timer(6.0).timeout
	var idle_fps := (Engine.get_frames_drawn() - f0) * 1000.0 / (Time.get_ticks_msec() - t0)
	var draw_calls := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	var objects := Performance.get_monitor(Performance.OBJECT_COUNT)
	var nodes := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var mem := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	# Busy: drag something around for a second and time each frame's processing.
	var worst := 0.0
	var total := 0.0
	var n := 0
	var scene := get_tree().current_scene
	var grab := Vector2(540, 1900)
	if label == "seating" or type == "seating":
		var t: Control = scene.tokens[0]
		grab = t.position + t.size * 0.5
	elif type == "fibbing":
		grab = scene.magnifier.position + scene.magnifier.size * 0.5
	_mouse(grab, true)
	for i in 60:
		_move(grab + Vector2(sin(i * 0.2) * 300, -i * 12))
		await get_tree().process_frame
		await get_tree().process_frame
		# Engine's own CPU time for the last frame (not the idle sleep between frames).
		var ms: float = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		worst = maxf(worst, ms)
		total += ms
		n += 1
	_mouse(grab + Vector2(0, -720), false)
	lines.append("%-8s idle redraws %5.1f/s | drag frame avg %5.2f ms, worst %5.2f ms | draw calls %4d | nodes %4d, objects %5d | static mem %5.1f MB" % [
		label if type == "" else "%s %d" % [type, level + 1], idle_fps, total / n, worst, draw_calls, nodes, objects, mem])
	await get_tree().create_timer(0.5).timeout


func _mouse(p: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = p
	e.global_position = p
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	get_viewport().push_input(e, true)


func _move(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(e, true)
