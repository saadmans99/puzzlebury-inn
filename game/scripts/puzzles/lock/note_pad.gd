class_name NotePad
extends Control
## Ten digit notes (0-9). Tap to cycle: blank -> crossed out (not in the code)
## -> circled (in the code) -> blank. Purely a thinking aid for the player.

signal changed

enum { BLANK, CROSSED, CIRCLED }

var notes := [BLANK, BLANK, BLANK, BLANK, BLANK, BLANK, BLANK, BLANK, BLANK, BLANK]


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var d := clampi(int(event.position.x / (size.x / 10.0)), 0, 9)
		notes[d] = (notes[d] + 1) % 3
		Game.buzz(6)
		Sfx.play("letter", 0.9)
		queue_redraw()
		changed.emit()
		accept_event()


func set_note(d: int, v: int) -> void:
	notes[d] = v
	queue_redraw()


func _draw() -> void:
	if size.y < 20:
		return   # not laid out yet
	var cw := size.x / 10.0
	var font: Font = UiTheme.title_font
	var fs := int(minf(cw, size.y) * 0.55)
	for d in 10:
		var r := Rect2(d * cw + 4, 0, cw - 8, size.y)
		var fill := Palette.CARD
		if notes[d] == CROSSED:
			fill = Palette.PENDING.lightened(0.3)
		DrawUtil.shape(self, DrawUtil.rounded_rect(r, cw * 0.25), fill, Palette.CARD_EDGE, 3.0)
		var s := str(d)
		var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var ink := Palette.INK if notes[d] != CROSSED else Color(Palette.INK_SOFT, 0.6)
		draw_string(font, Vector2(r.get_center().x - w / 2.0, r.get_center().y + fs * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
		if notes[d] == CROSSED:
			draw_line(r.position + Vector2(10, r.size.y - 12), r.end - Vector2(10, r.size.y - 12), Palette.BAD, 4.0, true)
		elif notes[d] == CIRCLED:
			draw_arc(r.get_center(), minf(r.size.x, r.size.y) * 0.42, 0, TAU, 28, Palette.GOOD, 4.5, true)
