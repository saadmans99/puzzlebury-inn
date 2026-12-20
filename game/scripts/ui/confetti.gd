class_name Confetti
extends Control
## One-shot confetti burst from both top corners. Frees itself when done.

const COLORS := [Color("#f28b82"), Color("#f6c445"), Color("#7fd1ae"), Color("#8ec5f0"), Color("#b58ad8"), Color("#f4a6c6")]
const LIFETIME := 3.2

var _pieces: Array = []
var _age := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var w := get_viewport_rect().size.x
	for i in 110:
		var left := i % 2 == 0
		var origin := Vector2(-20 if left else w + 20, 260)
		var ang := deg_to_rad(randf_range(-75, -20)) if left else deg_to_rad(randf_range(-160, -105))
		var speed := randf_range(900, 1700)
		_pieces.append({
			"p": origin, "v": Vector2(cos(ang), sin(ang)) * speed,
			"r": randf() * TAU, "vr": randf_range(-9, 9),
			"s": Vector2(randf_range(14, 24), randf_range(8, 14)),
			"c": COLORS[randi() % COLORS.size()], "wob": randf() * TAU,
		})


func _process(delta: float) -> void:
	_age += delta
	for p in _pieces:
		p["v"] = p["v"] * pow(0.35, delta) + Vector2(0, 1500) * delta
		p["p"] += p["v"] * delta + Vector2(sin(_age * 6.0 + p["wob"]) * 50.0 * delta, 0)
		p["r"] += p["vr"] * delta
	if _age > LIFETIME:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var fade := clampf((LIFETIME - _age) / 0.6, 0.0, 1.0)
	for p in _pieces:
		draw_set_transform(p["p"], p["r"], Vector2(1, absf(cos(_age * 5.0 + p["wob"]))))
		var s: Vector2 = p["s"]
		draw_rect(Rect2(-s / 2, s), Color(p["c"], fade))
	draw_set_transform(Vector2.ZERO)
