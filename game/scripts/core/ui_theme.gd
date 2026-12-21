extends Node
## Autoload: builds the global UI theme (fonts, buttons, panels) once at startup.

const BODY_FONT_PATH := "res://art/fonts/Nunito.ttf"
const TITLE_FONT_PATH := "res://art/fonts/Fredoka.ttf"

var body_font: FontVariation
var bold_font: FontVariation
var title_font: FontVariation
var theme: Theme


func _ready() -> void:
	body_font = make_font(BODY_FONT_PATH, 600)
	bold_font = make_font(BODY_FONT_PATH, 800)
	title_font = make_font(TITLE_FONT_PATH, 600)
	theme = _build_theme()
	get_tree().root.theme = theme
	get_tree().node_added.connect(_on_node_added)


## Every button squishes a little under the finger.
func _on_node_added(n: Node) -> void:
	if n is BaseButton:
		var b := n as BaseButton
		b.button_down.connect(func():
			b.pivot_offset = b.size / 2.0
			b.create_tween().tween_property(b, "scale", Vector2(0.94, 0.94), 0.06))
		b.button_up.connect(func():
			b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))


func make_font(path: String, weight: int) -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = load(path)
	var ts := TextServerManager.get_primary_interface()
	fv.variation_opentype = {ts.name_to_tag("wght"): weight}
	return fv


static func rounded_box(color: Color, radius: int, border := 0, border_color := Color.TRANSPARENT) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 10
	sb.anti_aliasing = true
	if border > 0:
		sb.set_border_width_all(border)
		sb.border_color = border_color
	return sb


func _build_theme() -> Theme:
	var t := Theme.new()
	t.default_font = body_font
	t.default_font_size = 38

	t.set_color("font_color", "Label", Palette.INK)
	t.set_color("default_color", "RichTextLabel", Palette.INK)
	t.set_font("bold_font", "RichTextLabel", bold_font)
	t.set_font("normal_font", "RichTextLabel", body_font)

	var normal := rounded_box(Palette.ACCENT, 34)
	normal.content_margin_left = 36
	normal.content_margin_right = 36
	normal.content_margin_top = 18
	normal.content_margin_bottom = 22
	normal.shadow_color = Color(0.29, 0.23, 0.32, 0.18)
	normal.shadow_size = 2
	normal.shadow_offset = Vector2(0, 8)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Palette.ACCENT_DARK
	pressed.shadow_offset = Vector2(0, 3)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Palette.ACCENT.lightened(0.06)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Palette.PENDING
	disabled.shadow_size = 0
	t.set_stylebox("normal", "Button", normal)
	t.set_stylebox("pressed", "Button", pressed)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("hover_pressed", "Button", pressed)
	t.set_stylebox("disabled", "Button", disabled)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_font("font", "Button", title_font)
	t.set_font_size("font_size", "Button", 48)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Palette.INK_SOFT)

	var panel := rounded_box(Palette.CARD, 30, 3, Palette.CARD_EDGE)
	panel.shadow_color = Color(0.29, 0.23, 0.32, 0.08)
	panel.shadow_size = 6
	panel.shadow_offset = Vector2(0, 6)
	t.set_stylebox("panel", "PanelContainer", panel)

	# Lists that scroll: a slim rounded grip, and a soft shade at an edge with more beyond it.
	var track := StyleBoxEmpty.new()
	track.content_margin_left = 6
	track.content_margin_right = 6
	t.set_stylebox("scroll", "VScrollBar", track)
	t.set_stylebox("scroll_focus", "VScrollBar", track)
	t.set_stylebox("grabber", "VScrollBar", rounded_box(Color(Palette.INK, 0.22), 6))
	t.set_stylebox("grabber_highlight", "VScrollBar", rounded_box(Color(Palette.INK, 0.34), 6))
	t.set_stylebox("grabber_pressed", "VScrollBar", rounded_box(Color(Palette.INK, 0.34), 6))
	var shade := Gradient.new()
	shade.set_color(0, Color(Palette.INK, 0.0))
	shade.set_color(1, Color(Palette.INK, 0.16))
	var hint := GradientTexture2D.new()
	hint.gradient = shade
	hint.width = 4
	hint.height = 44
	hint.fill_from = Vector2(0, 0)
	hint.fill_to = Vector2(0, 1)
	t.set_icon("scroll_hint_vertical", "ScrollContainer", hint)
	return t
