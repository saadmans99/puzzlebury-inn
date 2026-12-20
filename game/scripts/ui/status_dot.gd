class_name StatusDot
extends Control
## Small round marker next to a wish/statement/clue: pending (ring), ok (green tick), broken (red cross).

enum { PENDING, OK, BROKEN }   # same values as SeatingPuzzle.Status

var status := PENDING:
	set(v):
		if v != status:
			status = v
			queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2(40, 40)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var c := size / 2.0
	var r := 15.0
	match status:
		OK:
			draw_circle(c, r, Palette.GOOD)
			draw_polyline(PackedVector2Array([c + Vector2(-7, 0), c + Vector2(-2, 6), c + Vector2(8, -6)]), Color.WHITE, 4.0, true)
		BROKEN:
			draw_circle(c, r, Palette.BAD)
			draw_line(c + Vector2(-6, -6), c + Vector2(6, 6), Color.WHITE, 4.0, true)
			draw_line(c + Vector2(6, -6), c + Vector2(-6, 6), Color.WHITE, 4.0, true)
		_:
			draw_arc(c, r - 2, 0, TAU, 24, Palette.PENDING, 4.0, true)
