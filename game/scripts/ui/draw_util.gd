class_name DrawUtil
extends RefCounted
## Shape helpers for procedural (vector) art.


## Rounded-square blob. p = 2 is an ellipse; higher p is boxier. Bottom slightly flattened.
static func squircle(c: Vector2, rx: float, ry: float, p := 2.6, n := 56) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var t := TAU * i / n
		var ct := cos(t)
		var st := sin(t)
		var x := signf(ct) * pow(absf(ct), 2.0 / p)
		var y := signf(st) * pow(absf(st), 2.0 / p)
		if y > 0.0:
			y *= 0.93
		pts.append(c + Vector2(x * rx, y * ry))
	return pts


static func ellipse(c: Vector2, rx: float, ry: float, rot := 0.0, n := 32) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var t := TAU * i / n
		pts.append(c + Vector2(cos(t) * rx, sin(t) * ry).rotated(rot))
	return pts


static func star(c: Vector2, r_out: float, r_in: float, points := 5) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in points * 2:
		var r := r_out if i % 2 == 0 else r_in
		var t := -PI / 2 + PI * i / points
		pts.append(c + Vector2(cos(t), sin(t)) * r)
	return pts


static func rounded_rect(r: Rect2, radius: float, n := 6) -> PackedVector2Array:
	var pts := PackedVector2Array()
	radius = minf(radius, minf(r.size.x, r.size.y) * 0.5)
	var corners := [
		[r.position + Vector2(r.size.x - radius, radius), -PI / 2],
		[r.position + Vector2(r.size.x - radius, r.size.y - radius), 0.0],
		[r.position + Vector2(radius, r.size.y - radius), PI / 2],
		[r.position + Vector2(radius, radius), PI],
	]
	for corner in corners:
		for i in n + 1:
			var t: float = corner[1] + (PI / 2) * i / n
			pts.append(corner[0] + Vector2(cos(t), sin(t)) * radius)
	return pts


static func closed(pts: PackedVector2Array) -> PackedVector2Array:
	var out := pts.duplicate()
	out.append(pts[0])
	return out


## Filled shape with an antialiased outline (the "sticker" look used everywhere).
static func shape(ci: CanvasItem, pts: PackedVector2Array, fill: Color, outline: Color, width: float) -> void:
	ci.draw_colored_polygon(pts, fill)
	if width > 0.0:
		ci.draw_polyline(closed(pts), outline, width, true)
