class_name RoomView
extends Control
## Draws the dining room behind the guests: wall, floor, windows, fireplace,
## table, stools and the waiting rug. Geometry is set by the seating screen.

var puzzle: SeatingPuzzle
var token_size := 180.0
var seat_points: Array[Vector2] = []     # where a seated guest's stool is
var wall_bottom := 600.0
var table_rect := Rect2()
var window_rects: Array[Rect2] = []
var fire_rect := Rect2()
var tray_rect := Rect2()

var hover_seat := -1:
	set(v):
		if v != hover_seat:
			hover_seat = v
			queue_redraw()
var hint_seat := -1
var hint_color := Color.WHITE
var hint_pulse := 0.0:
	set(v):
		hint_pulse = v
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if puzzle == null:
		return
	var w := size.x
	var u := token_size / 100.0

	# Wall with a soft stripe pattern, trim, then floor boards.
	draw_rect(Rect2(0, 0, w, wall_bottom), Palette.WALL)
	var stripe := 70.0
	var x := 0.0
	while x < w:
		draw_rect(Rect2(x, 0, stripe * 0.5, wall_bottom), Palette.WALL.darkened(0.025))
		x += stripe
	draw_rect(Rect2(0, wall_bottom, w, size.y - wall_bottom), Palette.FLOOR)
	var y := wall_bottom + 60.0
	var row := 0
	while y < size.y:
		draw_line(Vector2(0, y), Vector2(w, y), Palette.FLOOR_LINE, 3.0)
		var off := 140.0 if row % 2 == 0 else 0.0
		var bx := off
		while bx < w:
			draw_line(Vector2(bx, y - 60), Vector2(bx, y), Palette.FLOOR_LINE, 3.0)
			bx += 280.0
		y += 60.0
		row += 1
	draw_rect(Rect2(0, wall_bottom - 10, w, 22), Palette.WALL_TRIM)
	draw_rect(Rect2(0, wall_bottom + 10, w, 4), Palette.WALL_TRIM.darkened(0.08))

	for r in window_rects:
		_draw_window(r, u)
	if fire_rect.size.x > 0:
		_draw_fireplace(fire_rect, u)
		_draw_fire_glow(u)

	# Stools on the far side sit behind the table; near-side stools in front of it.
	for i in seat_points.size():
		if puzzle.seat_cells[i].y == 0:
			_draw_stool(i, u)
	_draw_table(u)
	for i in seat_points.size():
		if puzzle.seat_cells[i].y == 1:
			_draw_stool(i, u)

	_draw_tray(u)


func _draw_window(r: Rect2, u: float) -> void:
	var frame := Palette.FRAME
	var edge := Palette.WALL_TRIM.darkened(0.2)
	DrawUtil.shape(self, DrawUtil.rounded_rect(r.grow(10 * u * 0.8), 14 * u), frame, edge, 3.0)
	var glass := r
	draw_colored_polygon(DrawUtil.rounded_rect(glass, 8 * u), Palette.SKY)
	# Sky gradient bands + a little cloud.
	draw_rect(Rect2(glass.position.x, glass.position.y + glass.size.y * 0.55, glass.size.x, glass.size.y * 0.45), Palette.SKY_LIGHT)
	var cc := glass.position + Vector2(glass.size.x * 0.35, glass.size.y * 0.35)
	for o in [Vector2(-9, 2), Vector2(0, -4), Vector2(10, 1)]:
		draw_circle(cc + o * u * 1.1, 8.0 * u, Color(1, 1, 1, 0.9))
	draw_line(Vector2(r.get_center().x, r.position.y), Vector2(r.get_center().x, r.end.y), frame, 6.0 * u * 0.8)
	draw_line(Vector2(r.position.x, r.get_center().y), Vector2(r.end.x, r.get_center().y), frame, 6.0 * u * 0.8)
	# Sill
	var sill := Rect2(r.position.x - 16 * u, r.end.y + 6 * u, r.size.x + 32 * u, 9 * u)
	DrawUtil.shape(self, DrawUtil.rounded_rect(sill, 4 * u), frame, edge, 3.0)


func _draw_fireplace(r: Rect2, u: float) -> void:
	var brick := Palette.BRICK
	DrawUtil.shape(self, DrawUtil.rounded_rect(r, 10 * u), brick, brick.darkened(0.35), 3.0)
	# Brick pattern
	var by := r.position.y + 22 * u
	var i := 0
	while by < r.end.y - 6 * u:
		draw_line(Vector2(r.position.x + 6, by), Vector2(r.end.x - 6, by), brick.darkened(0.15), 2.0)
		by += 18 * u
		i += 1
	# Opening + flames
	var op := Rect2(r.position.x + r.size.x * 0.18, r.position.y + r.size.y * 0.38, r.size.x * 0.64, r.size.y * 0.56)
	draw_colored_polygon(DrawUtil.rounded_rect(op, op.size.x * 0.45, 8), Color("#3b2a2e"))
	var base := Vector2(op.get_center().x, op.end.y - 4 * u)
	_flame(base, op.size.x * 0.40, op.size.y * 0.75, Palette.FIRE)
	_flame(base + Vector2(0, -1 * u), op.size.x * 0.24, op.size.y * 0.48, Palette.FIRE_CORE)
	# Mantel
	var mantel := Rect2(r.position.x - 10 * u, r.position.y - 4 * u, r.size.x + 20 * u, 14 * u)
	DrawUtil.shape(self, DrawUtil.rounded_rect(mantel, 5 * u), Palette.WOOD, Palette.WOOD_DARK, 3.0)


func _flame(base: Vector2, wdt: float, hgt: float, col: Color) -> void:
	# Teardrop: round bottom half (right -> bottom -> left), then the pointed top.
	var pts := PackedVector2Array()
	var n := 18
	var c := base - Vector2(0, hgt * 0.3)
	for i in n + 1:
		var t := PI * i / n
		pts.append(c + Vector2(cos(t) * wdt * 0.5, sin(t) * hgt * 0.3))
	pts.append(c + Vector2(-wdt * 0.25, -hgt * 0.35))
	pts.append(base + Vector2(0, -hgt))
	pts.append(c + Vector2(wdt * 0.25, -hgt * 0.35))
	draw_colored_polygon(pts, col)


func _draw_fire_glow(u: float) -> void:
	for i in seat_points.size():
		if puzzle.seat_tags[i].has(SeatingPuzzle.TAG_FIRE):
			var p := seat_points[i]
			for k in 3:
				draw_colored_polygon(DrawUtil.ellipse(p, (62 - k * 14) * u, (30 - k * 6) * u), Color(1.0, 0.62, 0.25, 0.07))


func _draw_table(u: float) -> void:
	var t := table_rect
	if t.size.x <= 0:
		return
	# Legs, shadow, top, cloth runner.
	for lx in [t.position.x + 18 * u, t.end.x - 30 * u]:
		draw_rect(Rect2(lx, t.end.y - 4 * u, 12 * u, 22 * u), Palette.WOOD_DARK)
	draw_colored_polygon(DrawUtil.ellipse(Vector2(t.get_center().x, t.end.y + 22 * u), t.size.x * 0.48, 10 * u), Color(0.3, 0.2, 0.25, 0.12))
	DrawUtil.shape(self, DrawUtil.rounded_rect(t, 16 * u), Palette.WOOD, Palette.WOOD_DARK, 4.0)
	var runner := Rect2(t.position.x + t.size.x * 0.06, t.get_center().y - t.size.y * 0.22, t.size.x * 0.88, t.size.y * 0.44)
	draw_colored_polygon(DrawUtil.rounded_rect(runner, 8 * u), Palette.CLOTH)
	# Little centerpiece: a vase with a flower.
	var vc := Vector2(t.get_center().x, t.get_center().y + 2 * u)
	DrawUtil.shape(self, DrawUtil.ellipse(vc, 7 * u, 9 * u), Color("#8fb8de"), Color("#5f86ad"), 2.5)
	draw_circle(vc + Vector2(0, -13 * u), 5 * u, Color("#f28b82"))
	draw_circle(vc + Vector2(0, -13 * u), 2 * u, Palette.STAR)


func _draw_stool(i: int, u: float) -> void:
	var p := seat_points[i]
	var rx := 36 * u
	var ry := 13 * u
	if i == hover_seat:
		draw_colored_polygon(DrawUtil.ellipse(p, rx + 14 * u, ry + 10 * u), Color(1, 1, 1, 0.75))
	if i == hint_seat:
		var a := 0.35 + 0.45 * hint_pulse
		draw_colored_polygon(DrawUtil.ellipse(p, rx + 18 * u, ry + 13 * u), Color(hint_color, a))
		draw_polyline(DrawUtil.closed(DrawUtil.ellipse(p, rx + 18 * u, ry + 13 * u)), hint_color.darkened(0.3), 4.0, true)
	draw_rect(Rect2(p.x - 4 * u, p.y + ry * 0.3, 8 * u, 18 * u), Palette.STOOL_DARK)
	DrawUtil.shape(self, DrawUtil.ellipse(p + Vector2(0, 4 * u), rx, ry), Palette.STOOL_DARK, Palette.STOOL_DARK.darkened(0.25), 3.0)
	DrawUtil.shape(self, DrawUtil.ellipse(p, rx, ry), Palette.STOOL, Palette.STOOL_DARK.darkened(0.15), 3.0)
	draw_colored_polygon(DrawUtil.ellipse(p + Vector2(-rx * 0.3, -ry * 0.2), rx * 0.35, ry * 0.3), Color(1, 1, 1, 0.3))


func _draw_tray(u: float) -> void:
	var r := tray_rect
	if r.size.x <= 0:
		return
	DrawUtil.shape(self, DrawUtil.rounded_rect(r, 40 * u), Palette.RUG, Palette.RUG_EDGE, 5.0)
	var inner := r.grow(-14 * u)
	draw_polyline(DrawUtil.closed(DrawUtil.rounded_rect(inner, 30 * u)), Palette.RUG_EDGE, 3.0, true)
