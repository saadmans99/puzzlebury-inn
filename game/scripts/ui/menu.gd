extends Control
## Title + level select. Guests on the floor hop one at a time (cheap idle life).


## Level tile: number, stars earned, or a lock.
class LevelTile:
	extends Button
	var number := 1
	var earned := 0
	var locked := false

	func _init(n: int, s: int, is_locked: bool) -> void:
		number = n
		earned = s
		locked = is_locked
		disabled = is_locked
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(196, 210)
		var normal := UiTheme.rounded_box(Palette.CARD, 40, 4, Palette.CARD_EDGE)
		normal.shadow_color = Color(0.29, 0.23, 0.32, 0.12)
		normal.shadow_size = 4
		normal.shadow_offset = Vector2(0, 7)
		var pressed := normal.duplicate() as StyleBoxFlat
		pressed.bg_color = Palette.CARD.darkened(0.06)
		pressed.shadow_offset = Vector2(0, 2)
		add_theme_stylebox_override("normal", normal)
		add_theme_stylebox_override("hover", normal)
		add_theme_stylebox_override("pressed", pressed)
		add_theme_stylebox_override("hover_pressed", pressed)
		var off := UiTheme.rounded_box(Palette.WALL_TRIM.lightened(0.3), 40)
		add_theme_stylebox_override("disabled", off)
		add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	func _draw() -> void:
		var c := size / 2.0
		if locked:
			var body := Rect2(c + Vector2(-26, -8), Vector2(52, 42))
			draw_arc(c + Vector2(0, -10), 18, PI, TAU, 16, Palette.INK_SOFT, 8, true)
			draw_line(c + Vector2(-18, -10), c + Vector2(-18, -4), Palette.INK_SOFT, 8)
			draw_line(c + Vector2(18, -10), c + Vector2(18, -4), Palette.INK_SOFT, 8)
			draw_colored_polygon(DrawUtil.rounded_rect(body, 10), Palette.INK_SOFT)
			return
		var font: Font = UiTheme.title_font
		var txt := str(number)
		var fs := 84
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2(c.x - tw / 2.0, c.y + 18), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Palette.INK)
		for i in 3:
			var sc := Vector2(c.x + (i - 1) * 46, size.y - 40 + (-5 if i == 1 else 0))
			var pts := DrawUtil.star(sc, 19, 9.5)
			var on := i < earned
			draw_colored_polygon(pts, Palette.STAR if on else Palette.PENDING)
			draw_polyline(DrawUtil.closed(pts), (Palette.STAR if on else Palette.PENDING).darkened(0.3), 2.5, true)


var _parade: Array[GuestAvatar] = []
var _floor_y := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)

	var top_pad := Control.new()
	top_pad.custom_minimum_size.y = 120
	root.add_child(top_pad)

	var title := Label.new()
	title.text = Branding.GAME_TITLE
	title.add_theme_font_override("font", UiTheme.title_font)
	title.add_theme_font_size_override("font_size", 128)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(title)
	var sub := Label.new()
	sub.text = "prototype"
	sub.add_theme_color_override("font_color", Palette.INK_SOFT)
	sub.add_theme_font_size_override("font_size", 40)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(sub)

	var parade_space := Control.new()
	parade_space.custom_minimum_size.y = 300
	parade_space.name = "Parade"
	root.add_child(parade_space)

	# One section per room (puzzle type), in a scrolling list.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)
	var rooms := VBoxContainer.new()
	rooms.add_theme_constant_override("separation", 30)
	rooms.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rooms)
	for type in Game.ROOMS:
		rooms.add_child(_room_section(type))

	var footer := Label.new()
	footer.text = "v%s" % Branding.VERSION
	footer.add_theme_color_override("font_color", Palette.INK_SOFT)
	footer.add_theme_font_size_override("font_size", 30)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.size_flags_vertical = Control.SIZE_SHRINK_END
	root.add_child(footer)
	var bottom_pad := Control.new()
	bottom_pad.custom_minimum_size.y = 30
	root.add_child(bottom_pad)

	for id in ["barnacle", "smokey", "bob", "count", "chilly"]:
		var a := GuestAvatar.new()
		a.setup({"id": id})
		a.size = Vector2(170, 170)
		a.pivot_offset = Vector2(85, 156)

		add_child(a)
		_parade.append(a)
	resized.connect(_layout_parade)
	_layout_parade.call_deferred()
	var timer := Timer.new()
	timer.wait_time = 1.4
	timer.autostart = true
	timer.timeout.connect(_hop_someone)
	add_child(timer)


func on_back() -> void:
	get_tree().quit()


func _layout_parade() -> void:
	var space: Control = find_child("Parade", true, false)
	if space == null:
		return
	_floor_y = space.global_position.y + space.size.y - 40
	var n := _parade.size()
	var gap := 178.0
	var x0 := size.x / 2.0 - gap * (n - 1) / 2.0
	for i in n:
		_parade[i].position = Vector2(x0 + gap * i - 85, _floor_y - 156)
	queue_redraw()


func _hop_someone() -> void:
	var a: GuestAvatar = _parade[randi() % _parade.size()]
	var y := a.position.y
	var tw := a.create_tween()
	tw.tween_property(a, "position:y", y - 40, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(a, "position:y", y, 0.24).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	# Same cozy room language as the puzzles: striped wall, trim, wooden floor.
	var w := size.x
	var fy := _floor_y if _floor_y > 0 else size.y * 0.4
	draw_rect(Rect2(0, 0, w, size.y), Palette.FLOOR)
	draw_rect(Rect2(0, 0, w, fy), Palette.WALL)
	var x := 0.0
	while x < w:
		draw_rect(Rect2(x, 0, 35, fy), Palette.WALL.darkened(0.025))
		x += 70.0
	draw_rect(Rect2(0, fy - 10, w, 22), Palette.WALL_TRIM)
	var y := fy + 70.0
	while y < size.y:
		draw_line(Vector2(0, y), Vector2(w, y), Palette.FLOOR_LINE, 3.0)
		y += 60.0


func _room_section(type: String) -> Control:
	var center := CenterContainer.new()
	var section := PanelContainer.new()
	var sb := UiTheme.rounded_box(Color(Palette.CARD, 0.92), 48, 4, Palette.CARD_EDGE)
	sb.content_margin_left = 40
	sb.content_margin_right = 40
	sb.content_margin_top = 26
	sb.content_margin_bottom = 40
	section.add_theme_stylebox_override("panel", sb)
	center.add_child(section)
	var sbox := VBoxContainer.new()
	sbox.add_theme_constant_override("separation", 18)
	section.add_child(sbox)
	var room_title := Label.new()
	room_title.text = Game.room_name(type)
	room_title.add_theme_font_override("font", UiTheme.title_font)
	room_title.add_theme_font_size_override("font_size", 60)
	room_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sbox.add_child(room_title)
	var blurb := Label.new()
	blurb.text = Game.ROOMS[type]["blurb"]
	blurb.add_theme_color_override("font_color", Palette.INK_SOFT)
	blurb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sbox.add_child(blurb)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 24)
	sbox.add_child(grid)
	var levels := Game.pack(type)
	for i in levels.size():
		var tile := LevelTile.new(i + 1, Game.stars(type, i), not Game.is_unlocked(type, i))
		tile.pressed.connect(Game.goto_level.bind(type, i))
		grid.add_child(tile)
	if levels.is_empty():
		var soon := Label.new()
		soon.text = "Coming soon"
		soon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sbox.add_child(soon)
	return center
