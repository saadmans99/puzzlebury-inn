class_name Magnifier
extends Control
## The detective's magnifying glass the player drags onto a suspect to accuse them.

var glow := false:
	set(v):
		glow = v
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var s := size.x / 100.0
	var c := Vector2(42, 40) * s
	var r := 28.0 * s
	if glow:
		draw_circle(c, r + 10 * s, Color(Palette.STAR, 0.6))
	var handle_a := c + Vector2(r * 0.72, r * 0.72)
	var handle_b := c + Vector2(r * 1.85, r * 1.85)
	draw_line(handle_a, handle_b, Color("#6b4a32"), 13 * s, true)
	draw_line(handle_a + Vector2(2, 2) * s, handle_b, Color("#8a6040"), 7 * s, true)
	draw_circle(c, r, Color(0.82, 0.93, 1.0, 0.75))
	draw_arc(c + Vector2(-6, -6) * s, r * 0.55, PI * 1.05, PI * 1.55, 10, Color(1, 1, 1, 0.9), 4 * s, true)
	draw_arc(c, r, 0, TAU, 40, Color("#c9a24a"), 7 * s, true)
	draw_arc(c, r + 3 * s, 0, TAU, 40, Color("#8f6f2a"), 2 * s, true)
