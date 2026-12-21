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
var incident := ""                 # FibPuzzle.INCIDENTS key: a prop shows what happened
var highlight := -1:               # suspect spot to glow (hints, magnifier drag)
	set(v):
		if v != highlight:          # dragging sets it every frame: redraw only on a change
			highlight = v
			queue_redraw()

const PAPER := Color("#efe2f0")
# Wallpaper and floor are tiled textures made once (one draw call each instead of ~800 shapes).
static var _paper_tex: ImageTexture
static var _floor_tex: ImageTexture


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	if _paper_tex == null:
		_paper_tex = _make_paper()
		_floor_tex = _make_floor()


## 64x64 tile: diamonds on the corners and in the middle, so rows alternate when tiled.
static func _make_paper() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(PAPER)
	var dot := PAPER.darkened(0.05)
	for cy in [0, 32, 64]:
		for cx in [0, 32, 64]:
			if (cx == 32) != (cy == 32):
				continue   # centers at the corners and in the middle only
			for dy in range(-9, 10):
				for dx in range(-9 + absi(dy), 10 - absi(dy)):
					var x: int = cx + dx
					var y: int = cy + dy
					if x >= 0 and x < 64 and y >= 0 and y < 64:
						img.set_pixel(x, y, dot)
	return ImageTexture.create_from_image(img)


## 180x180 tile: four 90 px checker squares.
static func _make_floor() -> ImageTexture:
	var img := Image.create(180, 180, false, Image.FORMAT_RGBA8)
	img.fill(Color("#ead9c2"))
	img.fill_rect(Rect2i(90, 0, 90, 90), Color("#dcc5a8"))
	img.fill_rect(Rect2i(0, 90, 90, 90), Color("#dcc5a8"))
	return ImageTexture.create_from_image(img)


func _draw() -> void:
	var w := size.x
	var u := token_size / 100.0
	# Wallpaper with a soft diamond pattern, wainscot, checkered floor.
	draw_texture_rect(_paper_tex, Rect2(0, 0, w, wall_bottom), true)
	var wain := Rect2(0, wall_bottom - 90, w, 90)
	draw_rect(wain, Color("#c9a6c9"))
	draw_rect(Rect2(0, wain.position.y, w, 8), Color("#b48db4"))
	# The checker starts at the wall's foot (the texture tiles from the canvas origin).
	draw_set_transform(Vector2(0, wall_bottom))
	draw_texture_rect(_floor_tex, Rect2(0, 0, w, size.y - wall_bottom), true)
	draw_set_transform(Vector2.ZERO)

	if desk_rect.size.x > 0:
		_draw_portrait(Rect2(desk_rect.position.x + desk_rect.size.x * 0.1, desk_rect.position.y - 190 * u * 0.9, 120 * u, 140 * u * 0.9), u)
		_draw_desk(desk_rect, u)
		_draw_incident(desk_rect, u)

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
	var face := inner.get_center() + Vector2(0, -8 * u)
	draw_circle(face, inner.size.x * 0.22, Color("#f6c9a0"))
	draw_rect(Rect2(inner.position.x + inner.size.x * 0.2, inner.get_center().y + 6 * u, inner.size.x * 0.6, inner.size.y * 0.4), Color("#5a6f9a"))
	if incident == "portrait":
		# Someone drew a curly mustache on it.
		var m := face + Vector2(0, inner.size.x * 0.08)
		for sx in [-1.0, 1.0]:
			var pts := PackedVector2Array()
			for k in 9:
				var t := k / 8.0
				pts.append(m + Vector2(sx * t * 24 * u, -sin(t * PI) * 6 * u + t * t * t * -11 * u))
			draw_polyline(pts, Palette.INK, 6 * u, true)


## A prop for what happened, so the scene tells the story.
func _draw_incident(r: Rect2, u: float) -> void:
	var top := Vector2(r.position.x + r.size.x * 0.5, r.position.y)
	match incident:
		"mud":
			# A trail across the open floor beside the magnifier's spot (the suspects hide the rest).
			var y0 := home_rect.get_center().y if home_rect.size.y > 0 else size.y - 120 * u
			for k in 8:
				var side := 0.08 + k * 0.035 if k < 4 else 0.78 + (k - 4) * 0.035
				var p := Vector2(size.x * side, y0 - 30 * u + (k % 2) * 26 * u - k % 4 * 12 * u)
				draw_colored_polygon(DrawUtil.ellipse(p, 9 * u, 14 * u, 0.25), Color("#8a6a4a", 0.6))
				for t in 3:
					draw_circle(p + Vector2((t - 1) * 6 * u, -18 * u), 3 * u, Color("#8a6a4a", 0.6))
		"vase":
			# What's left of the vase, on the desk.
			for k in 5:
				var p := top + Vector2((k - 2) * 15 * u, -4 * u - (k % 2) * 6 * u)
				DrawUtil.shape(self, PackedVector2Array([p, p + Vector2(14, 4) * u, p + Vector2(4, -12) * u]), Color("#7fb3d8"), Color("#4f86ad"), 2.0)
			DrawUtil.shape(self, DrawUtil.ellipse(top + Vector2(38, -10) * u, 7 * u, 7 * u), Color("#f28b82"), Color("#c45c55"), 2.0)
		"cake":
			DrawUtil.shape(self, DrawUtil.ellipse(top + Vector2(0, -6 * u), 30 * u, 8 * u), Color.WHITE, Palette.CARD_EDGE, 2.0)
			for k in 5:
				draw_circle(top + Vector2((k - 2) * 9 * u, -8 * u + (k % 2) * 3 * u), 2.5 * u, Color("#c98a5a"))
			draw_line(top + Vector2(22, -12) * u, top + Vector2(40, -30) * u, Color("#9aa3ad"), 3 * u, true)
		"tea":
			var cup := Rect2(top + Vector2(-16, -26) * u, Vector2(32, 24) * u)
			DrawUtil.shape(self, DrawUtil.rounded_rect(cup, 8 * u), Color.WHITE, Palette.INK_SOFT, 2.0)
			draw_arc(cup.position + Vector2(cup.size.x, cup.size.y * 0.45), 8 * u, -PI * 0.5, PI * 0.5, 10, Palette.INK_SOFT, 2.5 * u, true)
			var shaker := Rect2(top + Vector2(26, -24) * u, Vector2(12, 22) * u)
			DrawUtil.shape(self, DrawUtil.rounded_rect(shaker, 4 * u), Color("#f4f4f4"), Palette.INK_SOFT, 2.0)
			for k in 3:
				draw_circle(shaker.position + Vector2((k + 1) * 3 * u, 4 * u), 1.2 * u, Palette.INK_SOFT)
		"piano":
			var font: Font = UiTheme.title_font
			for k in 3:
				var p := Vector2(size.x * (0.62 + k * 0.1), wall_bottom - 170 * u + (k % 2) * 30 * u)
				draw_circle(p, 8 * u, Color(Palette.ACCENT, 0.7))
				draw_line(p + Vector2(7 * u, 0), p + Vector2(7 * u, -30 * u), Color(Palette.ACCENT, 0.7), 3 * u)
				draw_line(p + Vector2(7 * u, -30 * u), p + Vector2(16 * u, -22 * u), Color(Palette.ACCENT, 0.7), 3 * u)
		"hat":
			var dome := PackedVector2Array()
			for i in 13:
				var t := PI + PI * i / 12.0
				dome.append(top + Vector2(cos(t) * 24 * u, sin(t) * 20 * u - 4 * u))
			DrawUtil.shape(self, dome, Color("#f2b33d"), Color("#b8862a"), 2.5)
			draw_rect(Rect2(top.x - 32 * u, top.y - 6 * u, 64 * u, 6 * u), Color("#b8862a"))
			DrawUtil.shape(self, DrawUtil.ellipse(top + Vector2(0, -26 * u), 16 * u, 7 * u), Color("#7fd1ae"), Color("#4fa883"), 2.0)
		"carrot":
			DrawUtil.shape(self, PackedVector2Array([top + Vector2(-28, -18) * u, top + Vector2(28, -18) * u, top + Vector2(18, 0) * u, top + Vector2(-18, 0) * u]), Color.WHITE, Palette.INK_SOFT, 2.0)
			draw_rect(Rect2(top + Vector2(-24, -20) * u, Vector2(48, 4) * u), Color("#e9a65a"))
			DrawUtil.shape(self, PackedVector2Array([top + Vector2(4, -18) * u, top + Vector2(14, -18) * u, top + Vector2(22, -44) * u]), Color("#f08a3c"), Color("#c0612a"), 2.0)
		"tiara":
			DrawUtil.shape(self, DrawUtil.rounded_rect(Rect2(top + Vector2(-30, -16) * u, Vector2(60, 16) * u), 8 * u), Color("#b58ad8"), Color("#8a5fb0"), 2.0)
			for k in 5:   # dotted outline where the tiara was
				draw_circle(top + Vector2((k - 2) * 10 * u, -26 * u - absf(k - 2) * -3 * u), 2 * u, Color(Palette.INK_SOFT, 0.7))
		"feathers":
			var y0 := home_rect.get_center().y if home_rect.size.y > 0 else size.y - 120 * u
			for k in 7:
				var side := 0.07 + k * 0.045 if k < 4 else 0.76 + (k - 4) * 0.06
				var p := Vector2(size.x * side, y0 - 40 * u + (k * 37 % 60) * u)
				var a := -0.8 + (k * 0.53)
				DrawUtil.shape(self, DrawUtil.ellipse(p, 6 * u, 15 * u, a), Color.WHITE, Palette.CARD_EDGE, 2.0)
				draw_line(p - Vector2(sin(a), -cos(a)) * 13 * u, p + Vector2(sin(a), -cos(a)) * 13 * u, Palette.CARD_EDGE, 1.5 * u)
		"cookies":
			var jar := Rect2(top + Vector2(-22, -44) * u, Vector2(44, 44) * u)
			DrawUtil.shape(self, DrawUtil.rounded_rect(jar, 10 * u), Color(0.85, 0.93, 1.0, 0.7), Color("#8fb3c9"), 2.0)
			draw_rect(Rect2(jar.position + Vector2(4, -8) * u, Vector2(36, 9) * u), Color("#c98a5a"))
			for k in 4:
				draw_circle(top + Vector2((k - 1.5) * 9 * u, -6 * u + (k % 2) * 3 * u), 2.5 * u, Color("#c98a5a"))
		"clock":
			var c := Vector2(size.x * 0.8, wall_bottom - 190 * u)
			DrawUtil.shape(self, DrawUtil.ellipse(c, 34 * u, 34 * u), Palette.CARD, Palette.WOOD_DARK, 4.0)
			for k in 12:
				var d := Vector2(sin(TAU * k / 12.0), -cos(TAU * k / 12.0))
				draw_circle(c + d * 27 * u, 2 * u, Palette.INK_SOFT)
			draw_line(c, c + Vector2(0, -20) * u, Palette.INK, 3.5 * u, true)
			draw_line(c, c + Vector2(-13, 6) * u, Palette.INK, 4.5 * u, true)
			draw_arc(c, 42 * u, -PI * 0.9, -PI * 0.35, 12, Palette.ACCENT, 3 * u, true)   # "turned back"
		"socks":
			var s := PackedVector2Array([top + Vector2(-20, -40) * u, top + Vector2(-4, -40) * u, top + Vector2(-4, -14) * u,
				top + Vector2(20, -14) * u, top + Vector2(20, 0) * u, top + Vector2(-20, 0) * u])
			DrawUtil.shape(self, s, Color("#f6f0e2"), Palette.INK_SOFT, 2.0)
			for k in 3:
				draw_line(top + Vector2(-20, -34 + k * 8) * u, top + Vector2(-4, -34 + k * 8) * u, Palette.BAD, 2.5 * u)
			for k in 3:   # whiff lines
				var p := top + Vector2(26 + k * 8, -30 - k * 6) * u
				draw_arc(p, 6 * u, PI * 0.2, PI * 1.2, 8, Color("#8fae6a"), 2.5 * u, true)
		"map":
			var m := Rect2(top + Vector2(-34, -22) * u, Vector2(68, 22) * u)
			DrawUtil.shape(self, DrawUtil.rounded_rect(m, 3 * u), Color("#efd9a6"), Color("#b8924a"), 2.0)
			draw_line(m.position + Vector2(16, 6) * u, m.position + Vector2(24, 14) * u, Palette.BAD, 3 * u)
			draw_line(m.position + Vector2(24, 6) * u, m.position + Vector2(16, 14) * u, Palette.BAD, 3 * u)
			draw_circle(m.end - Vector2(6, 16) * u, 10 * u, Color("#c9a6c9"))   # the bite, in wall color
		"yarn":
			var y0 := home_rect.get_center().y if home_rect.size.y > 0 else size.y - 120 * u
			var ball := Vector2(size.x * 0.16, y0)
			var pts := PackedVector2Array()
			for k in 40:
				var t := k / 39.0
				pts.append(ball.lerp(Vector2(size.x * 0.88, y0 - 20 * u), t) + Vector2(0, sin(t * 14.0) * 18 * u))
			draw_polyline(pts, Color("#e0605f"), 3 * u, true)
			DrawUtil.shape(self, DrawUtil.ellipse(ball, 18 * u, 18 * u), Color("#e0605f"), Color("#b4403f"), 2.5)
			draw_arc(ball, 11 * u, 0.3, 2.6, 8, Color("#b4403f"), 2 * u, true)
		"bell":
			var b := Vector2(r.end.x - r.size.x * 0.18, r.position.y - 30 * u)
			for a in [-0.9, -0.5, 0.5, 0.9]:
				var d := Vector2(sin(a), -cos(a))
				draw_line(b + d * 24 * u, b + d * 36 * u, Palette.ACCENT, 3 * u, true)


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
