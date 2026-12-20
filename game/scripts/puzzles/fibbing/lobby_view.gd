class_name LobbyView
extends Control
## Draws the inn lobby behind the suspects: wallpaper, front desk with a bell,
## a portrait and a plant, floor spots where suspects stand, and the mark badges
## (? / truthful / fibbing) under each of them.

enum Mark { NONE = -1, FIB = 0, TRUTH = 1 }

var spots: Array[Vector2] = []     # where each suspect stands (feet)
var marks: Array = []              # Mark per suspect
var token_size := 180.0
var wall_bottom := 600.0
var desk_rect := Rect2()
var home_rect := Rect2()           # where the magnifier rests
var highlight := -1:               # suspect spot to glow (hints)
	set(v):
		highlight = v
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var w := size.x
	var u := token_size / 100.0
	# Wallpaper with a soft diamond pattern, wainscot, checkered floor.
	var paper := Color("#efe2f0")
	draw_rect(Rect2(0, 0, w, wall_bottom), paper)
	var step := 64.0
	var y := 0.0
	var row := 0
	while y < wall_bottom:
		var x := (step / 2.0 if row % 2 == 1 else 0.0)
		while x < w:
			draw_colored_polygon(PackedVector2Array([Vector2(x, y - 9), Vector2(x + 9, y), Vector2(x, y + 9), Vector2(x - 9, y)]), paper.darkened(0.05))
			x += step
		y += step / 2.0
		row += 1
	var wain := Rect2(0, wall_bottom - 90, w, 90)
	draw_rect(wain, Color("#c9a6c9"))
	draw_rect(Rect2(0, wain.position.y, w, 8), Color("#b48db4"))
	var tile := 90.0
	var fy := wall_bottom
	var r := 0
	while fy < size.y:
		var fx := 0.0
		var k := r
		while fx < w:
			draw_rect(Rect2(fx, fy, tile, tile), Color("#ead9c2") if k % 2 == 0 else Color("#dcc5a8"))
			fx += tile
			k += 1
		fy += tile
		r += 1

	if desk_rect.size.x > 0:
		_draw_portrait(Rect2(desk_rect.position.x + desk_rect.size.x * 0.1, desk_rect.position.y - 190 * u * 0.9, 120 * u, 140 * u * 0.9), u)
		_draw_desk(desk_rect, u)

	for i in spots.size():
		var p := spots[i]
		if i == highlight:
			draw_colored_polygon(DrawUtil.ellipse(p, 62 * u, 20 * u), Color(Palette.STAR, 0.55))
		draw_colored_polygon(DrawUtil.ellipse(p, 46 * u, 13 * u), Color(0.45, 0.32, 0.3, 0.18))
		_draw_badge(p + Vector2(0, 34 * u), i, u)

	if home_rect.size.x > 0:
		DrawUtil.shape(self, DrawUtil.rounded_rect(home_rect, 26 * u), Color(Palette.CARD, 0.85), Palette.CARD_EDGE, 3.0)


func _draw_desk(r: Rect2, u: float) -> void:
	DrawUtil.shape(self, DrawUtil.rounded_rect(r, 12 * u), Palette.WOOD, Palette.WOOD_DARK, 4.0)
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 14 * u), Palette.WOOD_DARK)
	for k in 3:
		var pr := Rect2(r.position.x + r.size.x * (0.08 + k * 0.31), r.position.y + 26 * u, r.size.x * 0.24, r.size.y - 40 * u)
		draw_polyline(DrawUtil.closed(DrawUtil.rounded_rect(pr, 6 * u)), Palette.WOOD_DARK, 3.0, true)
	# Service bell on the desk.
	var b := Vector2(r.end.x - r.size.x * 0.18, r.position.y)
	var dome := PackedVector2Array()
	for i in 13:
		var t := PI + PI * i / 12.0
		dome.append(b + Vector2(cos(t) * 20 * u, sin(t) * 16 * u))
	DrawUtil.shape(self, dome, Color("#f0c24b"), Color("#b8862a"), 2.5)
	draw_rect(Rect2(b.x - 26 * u, b.y - 2 * u, 52 * u, 5 * u), Color("#b8862a"))
	draw_circle(b + Vector2(0, -18 * u), 4 * u, Color("#b8862a"))
	# Little plant at the other end.
	var pot := Vector2(r.position.x + r.size.x * 0.16, r.position.y)
	for a in [-0.7, 0.0, 0.7]:
		var tip := pot + Vector2(sin(a) * 26 * u, -34 * u)
		DrawUtil.shape(self, DrawUtil.ellipse(pot.lerp(tip, 0.6), 7 * u, 16 * u, a), Color("#6cbf7a"), Color("#3f8f55"), 2.0)
	DrawUtil.shape(self, PackedVector2Array([pot + Vector2(-12, -12) * u, pot + Vector2(12, -12) * u, pot + Vector2(9, 0) * u, pot + Vector2(-9, 0) * u]), Color("#d9825b"), Color("#a85a3a"), 2.0)


func _draw_portrait(r: Rect2, u: float) -> void:
	DrawUtil.shape(self, DrawUtil.rounded_rect(r, 6 * u), Color("#c9a24a"), Color("#8f6f2a"), 3.0)
	var inner := r.grow(-9 * u)
	draw_rect(inner, Color("#a8c8e0"))
	draw_circle(inner.get_center() + Vector2(0, -8 * u), inner.size.x * 0.22, Color("#f6c9a0"))
	draw_rect(Rect2(inner.position.x + inner.size.x * 0.2, inner.get_center().y + 6 * u, inner.size.x * 0.6, inner.size.y * 0.4), Color("#5a6f9a"))


## Mark badge under a suspect: ? (unmarked), a green tick pill (truthful) or a red pill (fibbing).
func _draw_badge(at: Vector2, i: int, u: float) -> void:
	var m: int = marks[i] if i < marks.size() else Mark.NONE
	var font: Font = UiTheme.bold_font
	var fs := clampi(int(token_size * 0.2), 30, 42)
	var text := "?"
	var fill := Color(Palette.CARD, 0.95)
	var ink := Palette.INK_SOFT
	match m:
		Mark.TRUTH:
			text = "truthful"
			fill = Palette.GOOD
			ink = Color.WHITE
		Mark.FIB:
			text = "fibbing"
			fill = Palette.BAD
			ink = Color.WHITE
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var w := maxf(tw + 36, fs * 2.2)   # the "?" pill stays big enough to notice
	var r := Rect2(at.x - w / 2.0, at.y, w, fs + 18)
	DrawUtil.shape(self, DrawUtil.rounded_rect(r, r.size.y / 2.0), fill, fill.darkened(0.2) if m != Mark.NONE else Palette.CARD_EDGE, 2.5)
	draw_string(font, Vector2(r.get_center().x - tw / 2.0, r.position.y + fs + 4), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
