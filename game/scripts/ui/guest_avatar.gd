class_name GuestAvatar
extends Control
## A guest drawn from vector shapes: blob body, face, blush and one accessory.
## Color + accessory together identify a guest (so colorblind players can tell them apart).
## Idle cost is tiny: only an occasional blink triggers a redraw.

enum Mood { NEUTRAL, HAPPY, SAD }

const INK := Color("#3f3147")

var guest_color := Color.WHITE
var accessory := ""
var mood: Mood = Mood.NEUTRAL:
	set(v):
		if v != mood:
			mood = v
			queue_redraw()
var glow := false:
	set(v):
		glow = v
		queue_redraw()

var _blink := false
var _timer: Timer


func setup(guest: Dictionary) -> void:
	guest_color = guest["color"]
	accessory = guest["acc"]
	queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timer = Timer.new()
	_timer.one_shot = true
	add_child(_timer)
	_timer.timeout.connect(_on_blink_timer)
	_timer.start(randf_range(1.0, 5.0))


func _on_blink_timer() -> void:
	_blink = not _blink
	queue_redraw()
	_timer.start(0.12 if _blink else randf_range(2.5, 6.5))


func _draw() -> void:
	if size.x < 8.0:
		return   # not laid out yet
	var u := size.x / 100.0
	var c := Vector2(size.x * 0.5, size.y * 0.60)
	var rx := 40.0 * u
	var ry := 35.0 * u
	var outline := guest_color.darkened(0.45)
	var lw := maxf(2.0, 3.4 * u)

	draw_colored_polygon(DrawUtil.ellipse(Vector2(c.x, c.y + ry * 0.95), rx * 0.86, ry * 0.17), Color(0.3, 0.2, 0.25, 0.16))
	if glow:
		draw_colored_polygon(DrawUtil.squircle(c, rx + 8 * u, ry + 8 * u), Color(1, 1, 1, 0.9))
		draw_polyline(DrawUtil.closed(DrawUtil.squircle(c, rx + 8 * u, ry + 8 * u)), Palette.STAR, 2.5 * u, true)

	var body := DrawUtil.squircle(c, rx, ry)
	draw_colored_polygon(body, guest_color)
	draw_colored_polygon(DrawUtil.ellipse(c + Vector2(-rx * 0.42, -ry * 0.52), rx * 0.22, ry * 0.11, -0.5), Color(1, 1, 1, 0.38))
	_draw_back_accessory(c, rx, ry, u, lw)
	draw_polyline(DrawUtil.closed(body), outline, lw, true)
	_draw_face(c, rx, ry, u, lw)
	_draw_front_accessory(c, rx, ry, u, lw)


func _draw_face(c: Vector2, rx: float, ry: float, u: float, lw: float) -> void:
	var e1 := c + Vector2(-rx * 0.34, -ry * 0.10)
	var e2 := c + Vector2(rx * 0.34, -ry * 0.10)
	var er := 5.4 * u
	for side in [-1.0, 1.0]:
		draw_colored_polygon(DrawUtil.ellipse(c + Vector2(side * rx * 0.6, ry * 0.14), 7.5 * u, 4.2 * u), Palette.BLUSH)

	match mood:
		Mood.HAPPY:
			for e in [e1, e2]:
				draw_arc(e + Vector2(0, er * 0.4), er * 1.05, PI * 1.12, PI * 1.88, 12, INK, lw * 0.95, true)
			var mouth := PackedVector2Array()
			var mc := c + Vector2(0, ry * 0.10)
			for i in 13:
				var t := PI * i / 12.0
				mouth.append(mc + Vector2(cos(t) * 8.0 * u, sin(t) * 7.0 * u))
			draw_colored_polygon(mouth, Color("#8c3b4f"))
			draw_colored_polygon(DrawUtil.ellipse(mc + Vector2(0, 4.2 * u), 4.0 * u, 2.2 * u), Color("#f07f8f"))
		Mood.SAD:
			for i in 2:
				var e: Vector2 = [e1, e2][i]
				var dir := -1.0 if i == 0 else 1.0
				draw_colored_polygon(DrawUtil.ellipse(e + Vector2(0, er * 0.2), er * 0.78, er * 0.9), INK)
				draw_line(e + Vector2(-dir * er * 1.3, -er * 1.9), e + Vector2(dir * er * 0.9, -er * 1.3), INK, lw * 0.8, true)
			draw_arc(c + Vector2(0, ry * 0.30), 7.0 * u, PI * 1.2, PI * 1.8, 12, INK, lw * 0.85, true)
			var drop := c + Vector2(rx * 0.82, -ry * 0.42)
			var tear := PackedVector2Array([drop + Vector2(0, -6 * u)])
			for i in 11:
				var t := PI * i / 10.0
				tear.append(drop + Vector2(cos(t) * 3.6 * u, sin(t) * 3.6 * u + 1.0 * u))
			draw_colored_polygon(tear, Color("#7cc4ef"))
		_:
			for e in [e1, e2]:
				if _blink:
					draw_line(e + Vector2(-er, 0), e + Vector2(er, 0), INK, lw * 0.9, true)
				else:
					draw_colored_polygon(DrawUtil.ellipse(e, er * 0.85, er), INK)
					draw_colored_polygon(DrawUtil.ellipse(e + Vector2(-er * 0.28, -er * 0.4), er * 0.3, er * 0.3), Color.WHITE)
			draw_arc(c + Vector2(0, ry * 0.06), 6.0 * u, PI * 0.18, PI * 0.82, 12, INK, lw * 0.85, true)


## Hats sit on top of the head; drawn before the body outline so the outline stays crisp.
func _draw_back_accessory(c: Vector2, rx: float, ry: float, u: float, lw: float) -> void:
	var top := c.y - ry
	match accessory:
		"beret":
			var col := Color("#c4506c")
			DrawUtil.shape(self, DrawUtil.ellipse(Vector2(c.x + rx * 0.14, top + 3 * u), rx * 0.66, ry * 0.22, -0.14), col, col.darkened(0.4), lw * 0.8)
			DrawUtil.shape(self, DrawUtil.ellipse(Vector2(c.x + rx * 0.2, top - 5.5 * u), 2.6 * u, 3.2 * u), col, col.darkened(0.4), lw * 0.6)
		"beanie":
			var col := Color("#4f80d6")
			var cap_y := c.y - ry * 0.48
			var pts := PackedVector2Array()
			for p in DrawUtil.squircle(c, rx * 1.04, ry * 1.06):
				if p.y <= cap_y:
					pts.append(p)
			if pts.size() > 2:
				DrawUtil.shape(self, pts, col, col.darkened(0.4), lw * 0.8)
			var band := Rect2(c.x - rx * 0.98, cap_y - 5 * u, rx * 1.96, 9 * u)
			DrawUtil.shape(self, DrawUtil.rounded_rect(band, 4 * u), col.lightened(0.25), col.darkened(0.4), lw * 0.7)
			DrawUtil.shape(self, DrawUtil.ellipse(Vector2(c.x, top - 6 * u), 6.5 * u, 6.5 * u), Color("#fff4e6"), col.darkened(0.4), lw * 0.7)
		"tophat":
			var col := Color("#3d3346")
			var crown := Rect2(c.x - rx * 0.36, top - 24 * u, rx * 0.72, 26 * u)
			DrawUtil.shape(self, DrawUtil.rounded_rect(crown, 3 * u), col, col.darkened(0.3), lw * 0.6)
			draw_rect(Rect2(crown.position.x, crown.end.y - 9 * u, crown.size.x, 5 * u), Color("#e25b63"))
			var brim := Rect2(c.x - rx * 0.62, top + 0.5 * u, rx * 1.24, 5.5 * u)
			DrawUtil.shape(self, DrawUtil.rounded_rect(brim, 2.7 * u), col, col.darkened(0.3), lw * 0.6)
		"sprout":
			var green := Color("#5fb86e")
			var base := Vector2(c.x, top + 1 * u)
			var tip := Vector2(c.x + 1 * u, top - 12 * u)
			draw_line(base, tip, green.darkened(0.3), lw * 0.9, true)
			DrawUtil.shape(self, DrawUtil.ellipse(tip + Vector2(-6 * u, -2 * u), 7 * u, 3.6 * u, -0.5), green, green.darkened(0.35), lw * 0.6)
			DrawUtil.shape(self, DrawUtil.ellipse(tip + Vector2(6 * u, -3 * u), 7 * u, 3.6 * u, 0.5), green, green.darkened(0.35), lw * 0.6)


func _draw_front_accessory(c: Vector2, rx: float, ry: float, u: float, lw: float) -> void:
	match accessory:
		"bow":
			var col := Color("#e8577a")
			var k := c + Vector2(rx * 0.55, -ry * 0.78)
			for side in [-1.0, 1.0]:
				var wing := PackedVector2Array([k, k + Vector2(side * 11 * u, -7 * u), k + Vector2(side * 11 * u, 7 * u)])
				DrawUtil.shape(self, wing, col, col.darkened(0.4), lw * 0.7)
			DrawUtil.shape(self, DrawUtil.ellipse(k, 3.6 * u, 3.6 * u), col.lightened(0.15), col.darkened(0.4), lw * 0.6)
		"glasses":
			for side in [-1.0, 1.0]:
				draw_arc(c + Vector2(side * rx * 0.34, -ry * 0.10), 10.5 * u, 0, TAU, 28, INK, lw * 0.7, true)
			draw_line(c + Vector2(-rx * 0.34 + 10.5 * u, -ry * 0.12), c + Vector2(rx * 0.34 - 10.5 * u, -ry * 0.12), INK, lw * 0.7, true)
		"flower":
			var fc := c + Vector2(-rx * 0.62, -ry * 0.74)
			for i in 5:
				var t := TAU * i / 5.0 - PI / 2
				DrawUtil.shape(self, DrawUtil.ellipse(fc + Vector2(cos(t), sin(t)) * 5.6 * u, 4.4 * u, 4.4 * u), Color("#fffaf2"), Color("#d9b4a0"), lw * 0.5)
			draw_colored_polygon(DrawUtil.ellipse(fc, 3.6 * u, 3.6 * u), Palette.STAR)
		"scarf":
			var col := Color("#e0645a")
			var y0 := c.y + ry * 0.30
			var y1 := y0 + 9 * u
			var pts := PackedVector2Array()
			for y in [y0, y1]:
				var hw := rx * pow(1.0 - pow(absf((y - c.y) / ry), 2.6), 1.0 / 2.6) * 0.98
				pts.append(Vector2(c.x - hw, y))
				pts.append(Vector2(c.x + hw, y))
			var band := PackedVector2Array([pts[0], pts[1], pts[3], pts[2]])
			DrawUtil.shape(self, band, col, col.darkened(0.4), lw * 0.7)
			var tail := Rect2(c.x + rx * 0.35, y0 + 4 * u, 9 * u, 18 * u)
			DrawUtil.shape(self, DrawUtil.rounded_rect(tail, 2.5 * u), col.darkened(0.08), col.darkened(0.4), lw * 0.7)
