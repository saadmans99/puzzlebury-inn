class_name GuestAvatar
extends Control
## A guest drawn from vector shapes: blob body, costume, face.
## Each character (see Cast) has its own costume and idle face (shown while waiting);
## happy/sad faces replace it, but eye gear (patch, shades, magnifier) stays on.
## Idle cost is tiny: only an occasional blink triggers a redraw.

enum Mood { NEUTRAL, HAPPY, SAD }

const INK := Color("#3f3147")
const DARK := Color("#2f2a36")
const GOLD := Color("#efc24b")

var cast_id := ""
var guest_color := Color.WHITE
var outline := Color.BLACK
var mood: Mood = Mood.NEUTRAL:
	set(v):
		if v != mood:
			mood = v
			queue_redraw()
var glow := false:
	set(v):
		glow = v
		queue_redraw()

var _who := {}
var _blink := false
var _timer: Timer
# Per-draw geometry (set at the top of _draw).
var u := 1.0
var c := Vector2.ZERO
var rx := 1.0
var ry := 1.0
var lw := 2.0


func setup(guest: Dictionary) -> void:
	cast_id = guest["id"]
	_who = Cast.get_char(cast_id)
	guest_color = Cast.color(cast_id)
	outline = Color("#8d9fc0") if guest_color.get_luminance() > 0.85 else guest_color.darkened(0.45)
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
	if size.x < 8.0 or _who.is_empty():
		return   # not set up / laid out yet
	u = size.x / 100.0
	c = Vector2(size.x * 0.5, size.y * 0.60)
	rx = 40.0 * u
	ry = 35.0 * u
	lw = maxf(2.0, 3.4 * u)
	var ghost: bool = _who.get("body", "") == "ghost"

	var shadow_y := c.y + ry * (1.12 if ghost else 0.95)
	draw_colored_polygon(DrawUtil.ellipse(Vector2(c.x, shadow_y), rx * (0.62 if ghost else 0.86), ry * 0.15), Color(0.3, 0.2, 0.25, 0.14))
	var body := _ghost_body() if ghost else DrawUtil.squircle(c, rx, ry)
	if glow:
		draw_colored_polygon(_grown(body, 8 * u), Color(1, 1, 1, 0.92))
		draw_polyline(DrawUtil.closed(_grown(body, 8 * u)), Palette.STAR, 3.0 * u, true)

	_draw_behind()
	draw_colored_polygon(body, guest_color)
	draw_colored_polygon(DrawUtil.ellipse(c + Vector2(-rx * 0.42, -ry * 0.52), rx * 0.22, ry * 0.11, -0.5), Color(1, 1, 1, 0.4))
	_draw_headgear()
	draw_polyline(DrawUtil.closed(body), outline, lw, true)
	_draw_face()
	_draw_front()


func _grown(pts: PackedVector2Array, by: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(c + (p - c).normalized() * ((p - c).length() + by))
	return out


func _ghost_body() -> PackedVector2Array:
	var pts := PackedVector2Array()
	var top := DrawUtil.squircle(c, rx * 0.9, ry, 2.2, 40)
	for i in range(20, 41):       # upper half, left -> right through the top
		pts.append(top[i % 40])
	var bottom := c.y + ry * 0.8
	pts.append(Vector2(c.x + rx * 0.9, bottom))
	var waves := 3
	for i in range(1, waves * 4):
		var t := float(i) / (waves * 4)
		var x := c.x + rx * 0.9 - t * rx * 1.8
		pts.append(Vector2(x, bottom + sin(t * TAU * waves) * 5.0 * u))
	pts.append(Vector2(c.x - rx * 0.9, bottom))
	return pts


# --- Face ------------------------------------------------------------------------

func _eye_pos(side: int) -> Vector2:
	return c + Vector2(side * rx * 0.34, -ry * 0.10)


func _draw_face() -> void:
	var keep: String = _who.get("keep", "")
	var eyes: String = _who.get("eyes", "dot")
	var mouth: String = _who.get("mouth", "smile")
	match mood:
		Mood.HAPPY:
			eyes = "happy"
			mouth = "coal_wide" if mouth == "coal" else ("cat" if mouth == "cat" else "open")
		Mood.SAD:
			eyes = "sad"
			mouth = "frown"

	for side in [-1.0, 1.0]:
		draw_colored_polygon(DrawUtil.ellipse(c + Vector2(side * rx * 0.6, ry * 0.15), 7.5 * u, 4.2 * u), Palette.BLUSH)

	match keep:
		"shades":
			_shades()
		"patch":
			_eye(eyes, -1)
			_patch()
		"magnifier":
			_eye(eyes, -1)
			_magnified_eye()
		_:
			_eye(eyes, -1)
			_eye(eyes, 1)

	var m := c + Vector2(0, ry * 0.08)
	match mouth:
		"smile":
			draw_arc(m, 6.0 * u, PI * 0.18, PI * 0.82, 12, INK, lw * 0.85, true)
		"grin":
			_half_moon(m + Vector2(0, -1 * u), 9.5 * u, 6.5 * u, Color.WHITE)
			if cast_id == "barnacle":
				draw_rect(Rect2(m + Vector2(2 * u, -0.5 * u), Vector2(3 * u, 3 * u)), GOLD)
		"smirk":
			draw_arc(m + Vector2(-3 * u, 0), 6.0 * u, PI * 0.1, PI * 0.6, 10, INK, lw * 0.85, true)
		"o":
			DrawUtil.shape(self, DrawUtil.ellipse(m + Vector2(0, 3 * u), 3.2 * u, 4.2 * u), Color("#8c3b4f"), INK, lw * 0.5)
		"fangs":
			draw_arc(m + Vector2(-2 * u, 0), 6.5 * u, PI * 0.1, PI * 0.75, 10, INK, lw * 0.85, true)
			_fangs(m + Vector2(-2 * u, 5.5 * u))
		"coal", "coal_wide":
			var w := 8.0 if mouth == "coal" else 11.0
			for i in 5:
				var t := PI * (0.2 + 0.6 * i / 4.0)
				draw_circle(m + Vector2(cos(t) * w * u, sin(t) * w * 0.6 * u + 2 * u), 1.6 * u, DARK)
		"mustache":
			draw_arc(m + Vector2(0, 4 * u), 4.5 * u, PI * 0.2, PI * 0.8, 10, INK, lw * 0.8, true)
		"lips":
			for s in [-1.0, 1.0]:
				draw_colored_polygon(DrawUtil.ellipse(m + Vector2(s * 2.2 * u, 3 * u), 2.8 * u, 2.2 * u), Color("#d9435f"))
		"cat":
			draw_colored_polygon(PackedVector2Array([m + Vector2(-2.5, -2) * u, m + Vector2(2.5, -2) * u, m + Vector2(0, 0.8) * u]), Color("#e86f8a"))
			draw_arc(m + Vector2(-2.6 * u, 1 * u), 2.6 * u, 0, PI, 8, INK, lw * 0.7, true)
			draw_arc(m + Vector2(2.6 * u, 1 * u), 2.6 * u, 0, PI, 8, INK, lw * 0.7, true)
		"flat":
			draw_line(m + Vector2(-5 * u, 3 * u), m + Vector2(4 * u, 2 * u), INK, lw * 0.85, true)
		"wavy":
			var pts := PackedVector2Array()
			for i in 7:
				pts.append(m + Vector2((-6 + i * 2) * u, (3 + (1.4 if i % 2 == 0 else -1.4)) * u))
			draw_polyline(pts, INK, lw * 0.7, true)
		"open":
			var mouth_pts := PackedVector2Array()
			var mc := m + Vector2(0, 1 * u)
			for i in 13:
				var t := PI * i / 12.0
				mouth_pts.append(mc + Vector2(cos(t) * 8.0 * u, sin(t) * 7.0 * u))
			draw_colored_polygon(mouth_pts, Color("#8c3b4f"))
			draw_colored_polygon(DrawUtil.ellipse(mc + Vector2(0, 4.2 * u), 4.0 * u, 2.2 * u), Color("#f07f8f"))
			if cast_id == "count":
				_fangs(mc + Vector2(0, 0.5 * u))
		"frown":
			draw_arc(m + Vector2(0, 8 * u), 6.5 * u, PI * 1.2, PI * 1.8, 12, INK, lw * 0.85, true)
			var drop := c + Vector2(rx * 0.85, -ry * 0.40)
			var tear := PackedVector2Array([drop + Vector2(0, -6 * u)])
			for i in 11:
				var t := PI * i / 10.0
				tear.append(drop + Vector2(cos(t) * 3.6 * u, sin(t) * 3.6 * u + 1.0 * u))
			draw_colored_polygon(tear, Color("#7cc4ef"))


func _eye(style: String, side: int) -> void:
	var e := _eye_pos(side)
	var er := 5.4 * u
	if _blink and style in ["dot", "round", "brave", "watery"]:
		draw_line(e + Vector2(-er, 0), e + Vector2(er, 0), INK, lw * 0.9, true)
		return
	match style:
		"dot", "brave", "watery":
			draw_colored_polygon(DrawUtil.ellipse(e, er * 0.85, er), INK)
			draw_colored_polygon(DrawUtil.ellipse(e + Vector2(-er * 0.28, -er * 0.4), er * 0.3, er * 0.3), Color.WHITE)
			if style == "brave":
				draw_line(e + Vector2(-side * er * 1.4, -er * 2.0), e + Vector2(side * er * 0.8, -er * 1.4), INK, lw * 0.9, true)
			if style == "watery":
				draw_colored_polygon(DrawUtil.ellipse(e + Vector2(0, er * 0.9), er * 0.9, er * 0.35), Color(0.55, 0.8, 1.0, 0.8))
				draw_line(e + Vector2(-side * er * 1.2, -er * 1.6), e + Vector2(side * er * 0.6, -er * 2.0), INK, lw * 0.7, true)
		"round":
			draw_colored_polygon(DrawUtil.ellipse(e, er * 1.05, er * 1.35), DARK)
			draw_colored_polygon(DrawUtil.ellipse(e + Vector2(-er * 0.35, -er * 0.5), er * 0.35, er * 0.38), Color.WHITE)
		"lidded":
			var half := PackedVector2Array()
			for i in 11:
				var t := PI * i / 10.0
				half.append(e + Vector2(cos(t) * er * 0.95, sin(t) * er * 0.8))
			draw_colored_polygon(half, INK)
			draw_line(e + Vector2(-er * 1.2, 0), e + Vector2(er * 1.2, -side * er * 0.15), INK, lw * 0.9, true)
		"closed", "happy":
			draw_arc(e + Vector2(0, er * 0.4), er * 1.05, PI * 1.12, PI * 1.88, 12, INK, lw * 0.95, true)
		"sleepy":
			draw_arc(e + Vector2(0, -er * 0.5), er * 1.0, PI * 0.15, PI * 0.85, 12, INK, lw * 0.9, true)
		"lashes":
			draw_arc(e + Vector2(0, -er * 0.5), er * 1.0, PI * 0.15, PI * 0.85, 12, INK, lw * 0.9, true)
			for k in 2:
				var a := PI * (0.3 + 0.35 * k)
				var base := e + Vector2(0, -er * 0.5) + Vector2(cos(a), sin(a)) * er
				draw_line(base, base + Vector2(cos(a), sin(a)) * er * 0.6, INK, lw * 0.6, true)
		"sad":
			draw_colored_polygon(DrawUtil.ellipse(e + Vector2(0, er * 0.2), er * 0.78, er * 0.9), INK)
			draw_line(e + Vector2(side * er * 1.3, -er * 1.9), e + Vector2(-side * er * 0.9, -er * 1.3), INK, lw * 0.8, true)


func _half_moon(at: Vector2, w: float, h: float, fill: Color) -> void:
	var pts := PackedVector2Array()
	for i in 13:
		var t := PI * i / 12.0
		pts.append(at + Vector2(cos(t) * w, sin(t) * h))
	DrawUtil.shape(self, pts, fill, INK, lw * 0.6)


func _fangs(at: Vector2) -> void:
	for s in [-1.0, 1.0]:
		var x := at + Vector2(s * 3.2 * u, 0)
		draw_colored_polygon(PackedVector2Array([x + Vector2(-1.6, 0) * u, x + Vector2(1.6, 0) * u, x + Vector2(0, 3.6) * u]), Color.WHITE)


func _patch() -> void:
	var e := _eye_pos(1)
	draw_line(c + Vector2(-rx * 0.75, -ry * 0.62), e + Vector2(5 * u, -3 * u), DARK, lw * 0.7, true)
	DrawUtil.shape(self, DrawUtil.ellipse(e + Vector2(0, 0.5 * u), 6.5 * u, 6 * u), DARK, DARK, 0)


func _shades() -> void:
	for side in [-1, 1]:
		var e := _eye_pos(side)
		var r := Rect2(e - Vector2(8.5, 6) * u, Vector2(17, 12) * u)
		DrawUtil.shape(self, DrawUtil.rounded_rect(r, 4 * u), DARK, DARK, 0)
		draw_line(r.position + Vector2(3, 3) * u, r.position + Vector2(7, 3) * u, Color(1, 1, 1, 0.6), 1.6 * u, true)
	draw_line(_eye_pos(-1) + Vector2(8.5 * u, -2 * u), _eye_pos(1) + Vector2(-8.5 * u, -2 * u), DARK, lw * 0.8, true)


func _magnified_eye() -> void:
	var e := _eye_pos(1) + Vector2(2 * u, 1 * u)
	var lens := 11.0 * u
	draw_line(e + Vector2(lens * 0.7, lens * 0.7), e + Vector2(lens * 1.6, lens * 1.9), Color("#5a4636"), 4.0 * u, true)
	draw_colored_polygon(DrawUtil.ellipse(e, lens, lens), Color(0.85, 0.95, 1.0, 0.55))
	var er := 5.4 * u * 1.6
	if _blink:
		draw_line(e + Vector2(-er, 0), e + Vector2(er, 0), INK, lw, true)
	else:
		draw_colored_polygon(DrawUtil.ellipse(e, er * 0.85, er), INK)
		draw_colored_polygon(DrawUtil.ellipse(e + Vector2(-er * 0.28, -er * 0.4), er * 0.3, er * 0.3), Color.WHITE)
	draw_arc(e, lens, 0, TAU, 32, Color("#5a4636"), 2.6 * u, true)


# --- Costumes ----------------------------------------------------------------------

## Things behind the head (collars, ears, headphone band).
func _draw_behind() -> void:
	var top := c.y - ry
	match cast_id:
		"count":
			for s in [-1.0, 1.0]:
				var wing := PackedVector2Array([
					Vector2(c.x + s * rx * 0.45, c.y + ry * 0.45),
					Vector2(c.x + s * rx * 1.12, c.y + ry * 0.2),
					Vector2(c.x + s * rx * 1.18, top - 6 * u),
				])
				DrawUtil.shape(self, wing, DARK, DARK, 0)
				var inner := PackedVector2Array([wing[0].lerp(wing[1], 0.3), wing[1].lerp(wing[2], 0.15), wing[2].lerp(wing[0], 0.25)])
				draw_colored_polygon(inner, Color("#b8324a"))
		"whiskers":
			for s in [-1.0, 1.0]:
				var ear := PackedVector2Array([
					Vector2(c.x + s * rx * 0.82, top + 12 * u),
					Vector2(c.x + s * rx * 0.66, top - 11 * u),
					Vector2(c.x + s * rx * 0.18, top + 3 * u),
				])
				DrawUtil.shape(self, ear, guest_color, outline, lw)
				var inner := PackedVector2Array([ear[0].lerp(ear[2], 0.25).lerp(ear[1], 0.2), ear[1].lerp(ear[0], 0.25).lerp(ear[2], 0.2), ear[2].lerp(ear[0], 0.25).lerp(ear[1], 0.2)])
				draw_colored_polygon(inner, Color("#f4a6b6"))
		"dj":
			draw_arc(Vector2(c.x, c.y - ry * 0.15), rx * 0.98, PI * 1.02, PI * 1.98, 28, DARK, 5.5 * u, true)


## Hats and hair (drawn over the body fill, under the body outline).
func _draw_headgear() -> void:
	var top := c.y - ry
	match cast_id:
		"barnacle":
			var crown := Rect2(c.x - rx * 0.55, top - 14 * u, rx * 1.1, 17 * u)
			DrawUtil.shape(self, DrawUtil.rounded_rect(crown, 7 * u), DARK, DARK, 0)
			DrawUtil.shape(self, DrawUtil.ellipse(Vector2(c.x, top + 3 * u), rx * 1.0, 6 * u), DARK, DARK, 0)
			var trim := DrawUtil.ellipse(Vector2(c.x, top + 3 * u), rx * 1.0, 6 * u, 0.0, 32).slice(17, 32)
			draw_polyline(trim, GOLD, lw * 0.5, true)
			var sk := Vector2(c.x, top - 6 * u)
			draw_circle(sk, 3.6 * u, Color.WHITE)
			draw_circle(sk + Vector2(-1.3, -0.3) * u, 0.9 * u, DARK)
			draw_circle(sk + Vector2(1.3, -0.3) * u, 0.9 * u, DARK)
		"smokey":
			var hat := Color("#5a4636")
			var dome := PackedVector2Array()
			for i in 17:
				var t := PI + PI * i / 16.0
				dome.append(Vector2(c.x, top + 3 * u) + Vector2(cos(t) * rx * 0.55, sin(t) * 15 * u))
			DrawUtil.shape(self, dome, hat, hat.darkened(0.35), lw * 0.6)
			draw_line(Vector2(c.x - rx * 0.53, top - 1 * u), Vector2(c.x + rx * 0.53, top - 1 * u), Color("#a8323f"), 3 * u)
			DrawUtil.shape(self, DrawUtil.rounded_rect(Rect2(c.x - rx * 0.78, top + 1 * u, rx * 1.56, 5 * u), 2.5 * u), hat, hat.darkened(0.35), lw * 0.6)
		"bob":
			var yel := Color("#f6c445")
			var dome := PackedVector2Array()
			for i in 17:
				var t := PI + PI * i / 16.0
				dome.append(Vector2(c.x, top + 5 * u) + Vector2(cos(t) * rx * 0.72, sin(t) * 17 * u))
			DrawUtil.shape(self, dome, yel, yel.darkened(0.4), lw * 0.7)
			draw_line(Vector2(c.x, top - 11 * u), Vector2(c.x, top + 4 * u), yel.darkened(0.2), 4 * u)
			DrawUtil.shape(self, DrawUtil.rounded_rect(Rect2(c.x - rx * 0.92, top + 3 * u, rx * 1.84, 5.5 * u), 2.7 * u), yel, yel.darkened(0.4), lw * 0.7)
		"granny":
			var hair := Color("#dcd6e2")
			var cap := PackedVector2Array()
			var cap_y := c.y - ry * 0.55
			for p in DrawUtil.squircle(c, rx * 1.03, ry * 1.04):
				if p.y <= cap_y:
					cap.append(p)
			if cap.size() > 2:
				DrawUtil.shape(self, cap, hair, hair.darkened(0.3), lw * 0.6)
			DrawUtil.shape(self, DrawUtil.ellipse(Vector2(c.x, top - 6 * u), 9 * u, 8 * u), hair, hair.darkened(0.3), lw * 0.6)
			draw_line(Vector2(c.x - 9 * u, top - 9 * u), Vector2(c.x + 9 * u, top - 3 * u), Color("#e86f8a"), 1.8 * u, true)
		"count":
			var hair := PackedVector2Array()
			var sq := DrawUtil.squircle(c, rx * 1.01, ry * 1.01, 2.6, 56)
			for i in range(31, 54):
				hair.append(sq[i])
			hair.append(Vector2(c.x + rx * 0.6, c.y - ry * 0.55))
			hair.append(Vector2(c.x, c.y - ry * 0.36))
			hair.append(Vector2(c.x - rx * 0.6, c.y - ry * 0.55))
			draw_colored_polygon(hair, DARK)
		"chilly":
			var crown := Rect2(c.x - rx * 0.32, top - 18 * u, rx * 0.64, 20 * u)
			DrawUtil.shape(self, DrawUtil.rounded_rect(crown, 3 * u), DARK, DARK, 0)
			draw_rect(Rect2(crown.position.x, crown.end.y - 7 * u, crown.size.x, 4 * u), Color("#e25b63"))
			DrawUtil.shape(self, DrawUtil.rounded_rect(Rect2(c.x - rx * 0.56, top + 1 * u, rx * 1.12, 5 * u), 2.5 * u), DARK, DARK, 0)
		"chef":
			var white := Color("#fffdf8")
			var edge := Color("#c9bfb2")
			var puffs := [[Vector2(c.x - rx * 0.36, top - 12 * u), 9.5 * u], [Vector2(c.x, top - 17 * u), 11.5 * u], [Vector2(c.x + rx * 0.36, top - 12 * u), 9.5 * u]]
			var band := Rect2(c.x - rx * 0.56, top - 8 * u, rx * 1.12, 11 * u)
			for pf in puffs:
				draw_circle(pf[0], pf[1] + lw * 0.6, edge)
			draw_colored_polygon(DrawUtil.rounded_rect(band.grow(lw * 0.6), 3 * u), edge)
			for pf in puffs:
				draw_circle(pf[0], pf[1], white)
			draw_colored_polygon(DrawUtil.rounded_rect(band, 3 * u), white)
			draw_line(Vector2(band.position.x + 4 * u, band.position.y + 2 * u), Vector2(band.end.x - 4 * u, band.position.y + 2 * u), edge, 1.5 * u)
		"snooze":
			var cap := Color("#6f8fd6")
			var base_l := Vector2(c.x - rx * 0.86, c.y - ry * 0.52)
			var base_r := Vector2(c.x + rx * 0.82, c.y - ry * 0.58)
			var tip := Vector2(c.x + rx * 1.16, top + 9 * u)
			var shape := PackedVector2Array([base_l, Vector2(c.x - rx * 0.6, top - 5 * u), Vector2(c.x + rx * 0.15, top - 15 * u),
				Vector2(c.x + rx * 0.78, top - 9 * u), tip, Vector2(c.x + rx * 0.66, top), base_r])
			DrawUtil.shape(self, shape, cap, cap.darkened(0.35), lw * 0.7)
			draw_line(base_l + Vector2(2 * u, -1 * u), base_r + Vector2(-2 * u, -1 * u), Color("#fffaf2"), 5 * u, true)
			DrawUtil.shape(self, DrawUtil.ellipse(tip, 5 * u, 5 * u), Color("#fffaf2"), cap.darkened(0.35), lw * 0.5)
		"duchess":
			var base := top + 5 * u
			var x0 := c.x - rx * 0.45
			var w := rx * 0.9
			var tiara := PackedVector2Array([Vector2(x0, base), Vector2(x0, base - 5 * u), Vector2(x0 + w * 0.17, base - 10 * u),
				Vector2(x0 + w * 0.33, base - 5 * u), Vector2(x0 + w * 0.5, base - 14 * u), Vector2(x0 + w * 0.67, base - 5 * u),
				Vector2(x0 + w * 0.83, base - 10 * u), Vector2(x0 + w, base - 5 * u), Vector2(x0 + w, base)])
			DrawUtil.shape(self, tiara, GOLD, GOLD.darkened(0.35), lw * 0.5)
			draw_circle(Vector2(c.x, base - 7 * u), 2.4 * u, Color("#e8577a"))
		"hunch":
			var tweed := Color("#a0754f")
			for s in [-1.0, 1.0]:
				var flap := PackedVector2Array([Vector2(c.x + s * rx * 0.62, top + 6 * u), Vector2(c.x + s * rx * 0.86, top + 8 * u), Vector2(c.x + s * rx * 0.8, top + 19 * u)])
				DrawUtil.shape(self, flap, tweed, tweed.darkened(0.35), lw * 0.5)
			var dome := PackedVector2Array()
			for i in 17:
				var t := PI + PI * i / 16.0
				dome.append(Vector2(c.x, top + 7 * u) + Vector2(cos(t) * rx * 0.74, sin(t) * 16 * u))
			DrawUtil.shape(self, dome, tweed, tweed.darkened(0.35), lw * 0.6)
			for k in [-0.4, 0.0, 0.4]:
				draw_line(Vector2(c.x + k * rx, top - 8 * u), Vector2(c.x + k * rx * 1.2, top + 6 * u), tweed.darkened(0.2), 1.5 * u)
			DrawUtil.shape(self, DrawUtil.ellipse(Vector2(c.x, top + 7 * u), rx * 0.5, 3.5 * u), tweed.darkened(0.1), tweed.darkened(0.35), lw * 0.5)


## Things in front of the face/body.
func _draw_front() -> void:
	match cast_id:
		"barnacle":
			draw_arc(Vector2(c.x - rx * 0.98, c.y + 4 * u), 3.2 * u, 0, TAU, 16, GOLD, 1.8 * u, true)
		"smokey":
			var m := c + Vector2(rx * 0.12, ry * 0.18)
			var tip := m + Vector2(16 * u, 3 * u)
			draw_line(m, tip, Color("#8a5632"), 5 * u, true)
			draw_line(tip - Vector2(2.5 * u, 0.5 * u), tip, Color("#bdbdbd"), 5 * u, true)
			draw_circle(tip + Vector2(0.6 * u, 0.1 * u), 1.6 * u, Color("#ff7a45"))
			var puffs := [[Vector2(3, -7), 2.6], [Vector2(6, -13), 3.4], [Vector2(3, -20), 4.2]]
			for pf in puffs:
				draw_circle(tip + (pf[0] as Vector2) * u, pf[1] * u, Color(0.75, 0.77, 0.8, 0.55))
		"bob":
			_band(c.y + ry * 0.48, 8 * u, Color("#8a5a3a"))
			var buckle := Rect2(c.x - 4 * u, c.y + ry * 0.48 - 1 * u, 8 * u, 6 * u)
			draw_rect(buckle, GOLD, false, 1.6 * u)
		"granny":
			for s in [-1.0, 1.0]:
				draw_arc(_eye_pos(int(s)), 9.5 * u, 0, TAU, 24, Color("#8a6f8f"), lw * 0.55, true)
			draw_line(_eye_pos(-1) + Vector2(9.5 * u, 0), _eye_pos(1) - Vector2(9.5 * u, 0), Color("#8a6f8f"), lw * 0.55, true)
			var ball := c + Vector2(rx * 0.78, ry * 0.72)
			draw_line(ball + Vector2(-14, -10) * u, ball + Vector2(4, 4) * u, Color("#c9a27a"), 2.2 * u, true)
			draw_line(ball + Vector2(-4, -14) * u, ball + Vector2(-2, 6) * u, Color("#c9a27a"), 2.2 * u, true)
			DrawUtil.shape(self, DrawUtil.ellipse(ball, 7 * u, 7 * u), Color("#f28ba8"), Color("#c45a7a"), lw * 0.5)
			draw_arc(ball + Vector2(-2, -1) * u, 5 * u, PI * 1.2, PI * 1.9, 8, Color("#c45a7a"), 1.4 * u, true)
		"count":
			draw_circle(Vector2(c.x, c.y + ry * 0.62), 3 * u, Color("#b8324a"))
		"chilly":
			var n0 := c + Vector2(-1 * u, ry * 0.02)
			var nose := PackedVector2Array([n0 + Vector2(0, -2.6 * u), n0 + Vector2(14 * u, 1.6 * u), n0 + Vector2(0, 2.6 * u)])
			DrawUtil.shape(self, nose, Color("#f39a4b"), Color("#c46a2a"), lw * 0.5)
			_band(c.y + ry * 0.5, 8 * u, Color("#5b8fd9"))
		"chef":
			var m := c + Vector2(0, ry * 0.14)
			for s in [-1.0, 1.0]:
				draw_colored_polygon(DrawUtil.ellipse(m + Vector2(s * 5.5 * u, 0), 6.2 * u, 2.8 * u, s * 0.25), Color("#5a3a2a"))
				draw_arc(m + Vector2(s * 11 * u, -2 * u), 2.4 * u, 0, TAU, 10, Color("#5a3a2a"), 1.6 * u, true)
		"snooze":
			if mood == Mood.NEUTRAL:
				_zee(c + Vector2(rx * 0.95, -ry * 0.25), 4 * u)
				_zee(c + Vector2(rx * 1.15, -ry * 0.55), 5.5 * u)
		"dj":
			for s in [-1.0, 1.0]:
				var cup := Rect2(Vector2(c.x + s * rx * 0.96 - 5 * u, c.y - ry * 0.32), Vector2(10 * u, 17 * u))
				DrawUtil.shape(self, DrawUtil.rounded_rect(cup, 4 * u), Color("#e8577a"), DARK, lw * 0.6)
		"duchess":
			for i in 9:
				var t := float(i) / 8.0
				var x := c.x - rx * 0.55 + t * rx * 1.1
				var y := c.y + ry * 0.42 + sin(t * PI) * 4 * u
				DrawUtil.shape(self, DrawUtil.ellipse(Vector2(x, y), 2.5 * u, 2.5 * u), Color("#fffaf2"), Color("#c9b8c4"), 1.0)
		"whiskers":
			for k in 3:
				var dx := (k - 1) * 5 * u
				draw_line(Vector2(c.x + dx, c.y - ry * 0.95), Vector2(c.x + dx * 0.9, c.y - ry * 0.72), guest_color.darkened(0.3), 2.2 * u, true)
			for s in [-1.0, 1.0]:
				for k in 3:
					var y := c.y + ry * 0.12 + (k - 1) * 3.2 * u
					draw_line(Vector2(c.x + s * rx * 0.42, y), Vector2(c.x + s * rx * 1.05, y + (k - 1) * 2.5 * u), INK, 1.3 * u, true)
		"archie":
			draw_circle(c + Vector2(0, ry * 0.02), 4.6 * u, Color("#e0605f"))
			draw_circle(c + Vector2(-1.4 * u, ry * 0.02 - 1.4 * u), 1.3 * u, Color(1, 1, 1, 0.7))
			var tc := c + Vector2(-rx * 0.92, ry * 0.5)
			var tissue := PackedVector2Array()
			for i in 10:
				var t := TAU * i / 10.0
				var r := (7.5 if i % 2 == 0 else 5.0) * u
				tissue.append(tc + Vector2(cos(t), sin(t)) * r)
			DrawUtil.shape(self, tissue, Color("#fffdf8"), Color("#b8c4d6"), 1.4 * u)


## A band around the lower body that follows the body's curve (belts, scarves).
func _band(y0: float, h: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for y in [y0, y0 + h]:
		var k := clampf(absf((y - c.y) / ry), 0.0, 0.99)
		var hw := rx * pow(1.0 - pow(k, 2.6), 1.0 / 2.6) * 0.98
		pts.append(Vector2(c.x - hw, y))
		pts.append(Vector2(c.x + hw, y))
	DrawUtil.shape(self, PackedVector2Array([pts[0], pts[1], pts[3], pts[2]]), col, col.darkened(0.35), lw * 0.6)


func _zee(at: Vector2, s: float) -> void:
	draw_polyline(PackedVector2Array([at + Vector2(-s, -s), at + Vector2(s, -s), at + Vector2(-s, s), at + Vector2(s, s)]), Color(INK, 0.6), 1.6 * u, true)
