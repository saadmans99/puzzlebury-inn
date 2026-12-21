class_name LibraryView
extends Control
## The Library behind the pattern/riddle puzzles: wooden bookshelves with colorful books.
## Also holds the static shape-drawing helper used by tiles and options.

var shelf_top := 0.0
var shelf_bottom := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var w := size.x
	draw_rect(Rect2(0, 0, w, size.y), Color("#f1e4d0"))
	if shelf_bottom <= shelf_top:
		return
	var wood := Color("#b98457")
	var wood_dark := Color("#8f5f3a")
	draw_rect(Rect2(0, shelf_top, w, shelf_bottom - shelf_top), Color("#a8754a"))
	var rows := 3
	var row_h := (shelf_bottom - shelf_top) / rows
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var cols := [Color("#f28b82"), Color("#7fd1ae"), Color("#8ec5f0"), Color("#f6c85f"), Color("#b58ad8"), Color("#f4a6c6"), Color("#a8c686")]
	for r in rows:
		var y0 := shelf_top + r * row_h
		var x := 16.0
		while x < w - 30:
			var bw := rng.randf_range(22, 40)
			var bh := row_h * rng.randf_range(0.6, 0.85)
			var col: Color = cols[rng.randi_range(0, cols.size() - 1)]
			var book := Rect2(x, y0 + row_h - 14 - bh, bw, bh)
			draw_rect(book, col)
			draw_rect(Rect2(book.position.x + 4, book.position.y + bh * 0.2, bw - 8, 4), col.lightened(0.35))
			draw_rect(book, col.darkened(0.3), false, 2.0)
			x += bw + rng.randf_range(2, 6)
			if rng.randf() < 0.08:
				x += 40
		draw_rect(Rect2(0, y0 + row_h - 14, w, 14), wood)
		draw_rect(Rect2(0, y0 + row_h - 3, w, 3), wood_dark)
	draw_rect(Rect2(0, shelf_bottom, w, size.y - shelf_bottom), Color("#d9c3a5"))


## A pattern symbol inside rect r: shape + color + turn + dots.
static func draw_symbol(ci: CanvasItem, r: Rect2, s: Dictionary) -> void:
	# A little above center and a touch smaller, so a turned shape's tip clears the dots.
	var c := r.get_center() - Vector2(0, r.size.y * 0.05)
	var rad := minf(r.size.x, r.size.y) * 0.33
	var col := Color(s["color"])
	var edge := col.darkened(0.4)
	var pts := PackedVector2Array()
	match s["shape"]:
		"circle":
			pts = DrawUtil.ellipse(c, rad, rad)
		"square":
			pts = DrawUtil.rounded_rect(Rect2(c - Vector2(rad, rad) * 0.85, Vector2(rad, rad) * 1.7), rad * 0.2)
		"triangle":
			for k in 3:
				var a := -PI / 2 + TAU * k / 3.0
				pts.append(c + Vector2(cos(a), sin(a)) * rad * 1.1)
		"star":
			pts = DrawUtil.star(c, rad * 1.1, rad * 0.5)
		"diamond":
			pts = PackedVector2Array([c + Vector2(0, -rad * 1.1), c + Vector2(rad * 0.8, 0), c + Vector2(0, rad * 1.1), c + Vector2(-rad * 0.8, 0)])
		"heart":
			for k in 24:
				var t := TAU * k / 24.0
				var x := 16 * pow(sin(t), 3)
				var y := -(13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t))
				pts.append(c + Vector2(x, y) * rad / 15.0)
	var turn := deg_to_rad(float(s["turn"]))
	if turn != 0.0:
		for i in pts.size():
			pts[i] = c + (pts[i] - c).rotated(turn)
	DrawUtil.shape(ci, pts, col, edge, 3.0)
	# Dots in a little row under the shape (inside the tile).
	var n: int = s["dots"]
	var dot_r := rad * 0.13
	var start := c.x - (n - 1) * dot_r * 1.4
	for k in n:
		ci.draw_circle(Vector2(start + k * dot_r * 2.8, r.end.y - dot_r * 2.2), dot_r, Palette.INK)
