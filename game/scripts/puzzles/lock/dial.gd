class_name Dial
extends Control
## One number wheel of the padlock. Tap the top half for +1, the bottom half for -1,
## or swipe up/down to roll. A revealed (hinted) dial is locked with a gold rim.

signal changed

var value := 0:
	set(v):
		value = posmod(v, 10)
		queue_redraw()
var locked := false:
	set(v):
		locked = v
		queue_redraw()
var good := false   # gold rim after a hint reveal

var _press_y := 0.0
var _rolled := 0
var _dragging := false


func _gui_input(event: InputEvent) -> void:
	if locked:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press_y = event.position.y
			_rolled = 0
			_dragging = true
		else:
			if _dragging and _rolled == 0:
				_step(1 if event.position.y < size.y / 2.0 else -1)
			_dragging = false
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		var steps := int((_press_y - event.position.y) / (size.y * 0.28))
		if steps != _rolled:
			_step(steps - _rolled)
			_rolled = steps
		accept_event()


func _step(d: int) -> void:
	value += d
	Game.buzz(6)
	Sfx.play("dial", 1.0 + 0.03 * value)
	changed.emit()


func _draw() -> void:
	if size.y < 20:
		return   # not laid out yet
	var r := Rect2(Vector2.ZERO, size)
	var face := Color("#fffaf0")
	var rim := Color("#8a6a2a") if not locked else Color("#e0a91f")
	DrawUtil.shape(self, DrawUtil.rounded_rect(r.grow(-2), size.x * 0.22), face, rim, 6.0 if locked else 4.0)
	# Neighbouring numbers peek above and below, like a real wheel.
	var font: Font = UiTheme.title_font
	var big := int(size.y * 0.42)
	var small := int(size.y * 0.2)
	_center_text(font, str(value), size.y * 0.5, big, Palette.INK)
	_center_text(font, str(posmod(value + 1, 10)), size.y * 0.15, small, Color(Palette.INK_SOFT, 0.55))
	_center_text(font, str(posmod(value - 1, 10)), size.y * 0.86, small, Color(Palette.INK_SOFT, 0.55))
	draw_line(Vector2(10, size.y * 0.28), Vector2(size.x - 10, size.y * 0.28), Color(Palette.INK, 0.12), 2.0)
	draw_line(Vector2(10, size.y * 0.72), Vector2(size.x - 10, size.y * 0.72), Color(Palette.INK, 0.12), 2.0)
	if not locked:
		var cx := size.x / 2.0
		draw_colored_polygon(PackedVector2Array([Vector2(cx - 12, 14), Vector2(cx + 12, 14), Vector2(cx, 2)]), Color(Palette.INK, 0.25))
		draw_colored_polygon(PackedVector2Array([Vector2(cx - 12, size.y - 14), Vector2(cx + 12, size.y - 14), Vector2(cx, size.y - 2)]), Color(Palette.INK, 0.25))


func _center_text(font: Font, s: String, cy: float, fs: int, col: Color) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, Vector2((size.x - w) / 2.0, cy + fs * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
