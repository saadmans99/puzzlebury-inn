class_name LockView
extends Control
## The back office behind the Safe puzzle (sage wall, shelf) and the big brass padlock.
## `shackle_lift` (0..1) animates the lock opening.

var body_rect := Rect2()
var shackle_lift := 0.0:
	set(v):
		shackle_lift = v
		queue_redraw()
var shake := 0.0:
	set(v):
		shake = v
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var w := size.x
	var wall := Color("#dfe9da")
	draw_rect(Rect2(0, 0, w, size.y), wall)
	var x := 0.0
	while x < w:
		draw_rect(Rect2(x, 0, 30, size.y), wall.darkened(0.025))
		x += 60.0
	if body_rect.size.x <= 0:
		return
	var floor_y := body_rect.end.y + body_rect.size.y * 0.15
	draw_rect(Rect2(0, floor_y, w, size.y - floor_y), Color("#d9c3a5"))
	draw_rect(Rect2(0, floor_y - 6, w, 12), Color("#b9a184"))

	var b := body_rect
	b.position.x += sin(shake * TAU * 3.0) * 14.0 * shake
	var brass := Color("#e8b84a")
	var brass_dark := Color("#a87a22")
	# Shackle: a thick U above the body; lifts when opened.
	var sw := b.size.x * 0.62
	var sh := b.size.y * 0.58
	var lift := shackle_lift * sh * 0.45
	var sc := Vector2(b.get_center().x, b.position.y - sh * 0.45 - lift)
	var thick := b.size.x * 0.085
	var steel := Color("#b9c2cc")
	for pass_i in 2:
		var col := steel.darkened(0.35) if pass_i == 0 else steel
		var t := thick + (6.0 if pass_i == 0 else 0.0)
		draw_arc(sc, sw / 2.0, PI, TAU, 32, col, t, true)
		draw_line(sc + Vector2(-sw / 2.0, 0), Vector2(sc.x - sw / 2.0, b.position.y + 10 + (0.0 if shackle_lift < 0.5 else -lift)), col, t, true)
		draw_line(sc + Vector2(sw / 2.0, 0), Vector2(sc.x + sw / 2.0, b.position.y + 10), col, t, true)
	draw_arc(sc + Vector2(-thick * 0.25, 0), sw / 2.0, PI * 1.1, PI * 1.45, 12, Color(1, 1, 1, 0.6), thick * 0.25, true)
	# Body.
	DrawUtil.shape(self, DrawUtil.rounded_rect(b, b.size.y * 0.16), brass, brass_dark, 6.0)
	draw_colored_polygon(DrawUtil.rounded_rect(Rect2(b.position + Vector2(14, 12), Vector2(b.size.x - 28, b.size.y * 0.18)), 14), Color(1, 1, 1, 0.22))
	for corner in [Vector2(0.06, 0.12), Vector2(0.94, 0.12), Vector2(0.06, 0.88), Vector2(0.94, 0.88)]:
		var rp: Vector2 = b.position + b.size * corner
		draw_circle(rp, 7, brass_dark)
		draw_circle(rp + Vector2(-1.5, -1.5), 3, Color(1, 1, 1, 0.5))
