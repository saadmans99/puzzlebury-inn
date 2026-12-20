extends Control
## Phase 0 "hello phone" scene: proves the build runs and reports device info.

var _taps := 0
var _button: Button
var _info: Label


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#f6efe4")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 48)
	add_child(box)

	var title := Label.new()
	title.text = Branding.GAME_TITLE
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 96)
	title.add_theme_color_override("font_color", Color("#4a3b52"))
	box.add_child(title)

	_button = Button.new()
	_button.text = "Tap me"
	_button.custom_minimum_size = Vector2(520, 160)
	_button.add_theme_font_size_override("font_size", 56)
	_button.pivot_offset = _button.custom_minimum_size / 2
	_button.pressed.connect(_on_pressed)
	box.add_child(_button)

	_info = Label.new()
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info.add_theme_font_size_override("font_size", 32)
	_info.add_theme_color_override("font_color", Color("#7a6a80"))
	box.add_child(_info)
	_update_info()


func _on_pressed() -> void:
	_taps += 1
	_button.text = "Tapped %d" % _taps
	var tw := create_tween()
	tw.tween_property(_button, "scale", Vector2(1.08, 1.08), 0.08)
	tw.tween_property(_button, "scale", Vector2.ONE, 0.12)
	_update_info()


func _update_info() -> void:
	var screen := DisplayServer.screen_get_size()
	_info.text = "v%s\n%s / %s\nscreen %dx%d  view %dx%d" % [
		Branding.VERSION, OS.get_name(), OS.get_model_name(),
		screen.x, screen.y, int(size.x), int(size.y)]
