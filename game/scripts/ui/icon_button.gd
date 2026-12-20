class_name IconButton
extends Button
## Round button with a vector icon: "back", "hint", "restart".

var icon_name := ""
## Small counter in the corner (e.g. hints left); empty hides it.
var badge := "":
	set(v):
		badge = v
		queue_redraw()


func _init(p_icon := "", diameter := 120.0) -> void:
	icon_name = p_icon
	custom_minimum_size = Vector2(diameter, diameter)
	focus_mode = Control.FOCUS_NONE
	var normal := _circle(Palette.CARD)
	add_theme_stylebox_override("normal", normal)
	add_theme_stylebox_override("hover", normal)
	add_theme_stylebox_override("pressed", _circle(Palette.CARD.darkened(0.06)))
	add_theme_stylebox_override("hover_pressed", _circle(Palette.CARD.darkened(0.06)))
	add_theme_stylebox_override("disabled", _circle(Palette.CARD))
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _circle(col: Color) -> StyleBoxFlat:
	var sb := UiTheme.rounded_box(col, 999, 4, Palette.CARD_EDGE)
	sb.shadow_color = Color(0.29, 0.23, 0.32, 0.12)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 5)
	return sb


func _draw() -> void:
	var c := size / 2.0
	var s := size.x / 100.0
	var ink := Palette.INK
	var w := 7.0 * s
	match icon_name:
		"back":
			draw_polyline(PackedVector2Array([c + Vector2(8, -20) * s, c + Vector2(-12, 0) * s, c + Vector2(8, 20) * s]), ink, w, true)
		"restart":
			draw_arc(c, 20 * s, -PI * 0.35, PI * 1.35, 24, ink, w, true)
			var tip := c + Vector2(cos(-PI * 0.35), sin(-PI * 0.35)) * 20 * s
			draw_colored_polygon(PackedVector2Array([tip + Vector2(-10, -9) * s, tip + Vector2(10, -2) * s, tip + Vector2(-2, 12) * s]), ink)
		"gear":
			draw_circle(c, 22 * s, ink)
			for k in 8:
				var a := TAU * k / 8.0
				draw_line(c + Vector2(cos(a), sin(a)) * 18 * s, c + Vector2(cos(a), sin(a)) * 30 * s, ink, 9 * s, true)
			draw_circle(c, 9 * s, Palette.CARD)
		"hint":
			var bulb := c + Vector2(0, -6) * s
			draw_colored_polygon(DrawUtil.ellipse(bulb, 19 * s, 19 * s), Palette.STAR)
			draw_polyline(DrawUtil.closed(DrawUtil.ellipse(bulb, 19 * s, 19 * s)), Palette.STAR.darkened(0.45), 4.0 * s, true)
			draw_rect(Rect2(c + Vector2(-9, 13) * s, Vector2(18, 13) * s), Palette.INK_SOFT)
			draw_line(c + Vector2(-9, 18) * s, c + Vector2(9, 18) * s, Palette.CARD, 2.5 * s)
			draw_arc(bulb + Vector2(-5, -4) * s, 8 * s, PI * 1.05, PI * 1.5, 8, Color(1, 1, 1, 0.8), 3.5 * s, true)
	if badge != "":
		var bc := Vector2(size.x * 0.84, size.y * 0.16)
		var br := size.x * 0.17
		draw_circle(bc, br, Palette.ACCENT)
		draw_arc(bc, br, 0, TAU, 20, Color.WHITE, 3.0, true)
		var font: Font = UiTheme.bold_font
		var fs := int(br * 1.3)
		var tw := font.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, bc + Vector2(-tw / 2.0, fs * 0.36), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
