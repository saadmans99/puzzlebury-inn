class_name StarRow
extends Control
## Row of 3 stars, `filled` of them gold. `pop` (0..1 per star) animates them in.

var filled := 0:
	set(v):
		filled = v
		queue_redraw()
var pops := [1.0, 1.0, 1.0]


func _init(star_size := 60.0) -> void:
	custom_minimum_size = Vector2(star_size * 3.6, star_size * 1.2)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Argument order suits tween_method(set_pop.bind(i), ...): the tweened value comes first.
func set_pop(v: float, i: int) -> void:
	pops[i] = v
	queue_redraw()


func _draw() -> void:
	var r := size.y * 0.45
	var gap := size.x / 3.0
	for i in 3:
		var c := Vector2(gap * (i + 0.5), size.y * 0.5 + (-r * 0.15 if i == 1 else 0.0))
		var on := i < filled
		var rr: float = r * (pops[i] if on else 1.0)
		if rr <= 0.5:
			rr = r
			on = false
		var fill := Palette.STAR if on else Palette.PENDING
		var edge := Palette.STAR.darkened(0.35) if on else Palette.PENDING.darkened(0.2)
		var pts := DrawUtil.star(c, rr, rr * 0.5)
		draw_colored_polygon(pts, fill)
		draw_polyline(DrawUtil.closed(pts), edge, maxf(2.0, r * 0.1), true)
