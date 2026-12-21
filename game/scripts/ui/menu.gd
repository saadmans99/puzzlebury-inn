extends Control
## Title screen: the inn as a little building (floors x rooms, upper floors open with stars),
## the daily puzzle, and settings. Tapping a room opens its level list.


## Level tile: number, stars earned, or a lock.
class LevelTile:
	extends Button
	var number := 1
	var earned := 0
	var locked := false

	func _init(n: int, s: int, is_locked: bool, tile := Vector2(196, 210)) -> void:
		number = n
		earned = s
		locked = is_locked
		disabled = is_locked
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = tile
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
		add_theme_stylebox_override("disabled", UiTheme.rounded_box(Palette.WALL_TRIM.lightened(0.3), 40))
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


## The inn: a roof and stacked floors, two rooms per floor. Emits the tapped room.
class InnView:
	extends Control
	signal room_tapped(type: String)
	const ROOM_COLORS := {"seating": Color("#f4e6d4"), "fibbing": Color("#efe2f0"), "lock": Color("#dfe9da"), "library": Color("#f1e4d0")}
	var _rooms := {}       # type -> Rect2
	var scroll: DragScroll # the menu list: a drag over the inn scrolls it, it doesn't open a room
	var _pressed_room := ""

	func _ready() -> void:
		custom_minimum_size = Vector2(0, 980)
		mouse_filter = Control.MOUSE_FILTER_PASS

	## A room opens when the finger lifts on the room it went down on, without scrolling.
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			var type := _room_at(e.position)
			if e.pressed:
				_pressed_room = type
			elif type != "" and type == _pressed_room and not (scroll and scroll.dragged):
				_pressed_room = ""
				Sfx.play("tap")
				room_tapped.emit(type)

	func _room_at(p: Vector2) -> String:
		for type in _rooms:
			if (_rooms[type] as Rect2).has_point(p):
				return type
		return ""

	func _draw() -> void:
		var w := size.x
		var x0 := 30.0
		var bw := w - 60.0
		var roof_h := 170.0
		var floor_h := 380.0
		var floors: int = Game.FLOORS.size()
		var base_y := roof_h + floors * floor_h
		# Roof with a sign.
		var roof := PackedVector2Array([Vector2(x0 - 24, roof_h), Vector2(w / 2.0, 14), Vector2(x0 + bw + 24, roof_h)])
		DrawUtil.shape(self, roof, Color("#c9665a"), Color("#8f3f38"), 5.0)
		var sign := Rect2(w / 2.0 - 150, roof_h - 92, 300, 66)
		DrawUtil.shape(self, DrawUtil.rounded_rect(sign, 14), Palette.CARD, Palette.WOOD_DARK, 4.0)
		_center(UiTheme.title_font, "The Inn", sign.get_center().y, 40, Palette.INK)
		DrawUtil.shape(self, DrawUtil.rounded_rect(Rect2(x0, roof_h, bw, floors * floor_h), 6), Color("#e9c9a3"), Palette.WOOD_DARK, 5.0)
		_rooms.clear()
		for f in floors:
			var fy := base_y - (f + 1) * floor_h
			var info: Dictionary = Game.FLOORS[f]
			var open := Game.floor_unlocked(f)
			var rooms: Array = info["rooms"]
			for k in rooms.size():
				var type: String = rooms[k]
				var r := Rect2(x0 + 22 + k * (bw - 44) / rooms.size(), fy + 22, (bw - 44) / rooms.size() - 22, floor_h - 44)
				_draw_room(r, type, open)
				if open:
					_rooms[type] = r
			draw_line(Vector2(x0, fy + floor_h), Vector2(x0 + bw, fy + floor_h), Palette.WOOD_DARK, 6.0)
			if not open:
				var lock_y := fy + floor_h / 2.0
				var plate := Rect2(w / 2.0 - 230, lock_y - 46, 460, 92)
				DrawUtil.shape(self, DrawUtil.rounded_rect(plate, 46), Color(Palette.INK, 0.88), Palette.INK, 2.0)
				_center(UiTheme.bold_font, "Collect %d stars to open" % int(info["stars"]), lock_y, 34, Color.WHITE)

	func _draw_room(r: Rect2, type: String, open: bool) -> void:
		var col: Color = ROOM_COLORS.get(type, Palette.WALL)
		if not open:
			col = col.darkened(0.25)
		DrawUtil.shape(self, DrawUtil.rounded_rect(r, 18), col, Palette.WOOD_DARK, 4.0)
		var icon_c := Vector2(r.get_center().x, r.position.y + r.size.y * 0.38)
		_icon(type, icon_c, r.size.x * 0.22)
		_cx = r.get_center().x
		_center(UiTheme.title_font, Game.room_name(type), r.position.y + r.size.y * 0.72, 40, Palette.INK)
		var total := Game.pack(type).size() * 3
		_center(UiTheme.bold_font, "%d / %d stars" % [Game.room_stars(type), total], r.position.y + r.size.y * 0.88, 28, Palette.INK_SOFT)
		_cx = 0.0

	func _icon(type: String, c: Vector2, s: float) -> void:
		match type:
			"seating":
				DrawUtil.shape(self, DrawUtil.rounded_rect(Rect2(c - Vector2(s, s * 0.25), Vector2(s * 2, s * 0.5)), 8), Palette.WOOD, Palette.WOOD_DARK, 3.0)
				for dx in [-0.6, 0.0, 0.6]:
					DrawUtil.shape(self, DrawUtil.ellipse(c + Vector2(dx * s, s * 0.6), s * 0.22, s * 0.09), Palette.STOOL, Palette.STOOL_DARK, 2.0)
			"fibbing":
				var dome := PackedVector2Array()
				for i in 13:
					var t := PI + PI * i / 12.0
					dome.append(c + Vector2(cos(t) * s * 0.7, sin(t) * s * 0.6 + s * 0.3))
				DrawUtil.shape(self, dome, Color("#f0c24b"), Color("#b8862a"), 3.0)
				draw_rect(Rect2(c.x - s * 0.9, c.y + s * 0.28, s * 1.8, s * 0.16), Color("#b8862a"))
				draw_circle(c + Vector2(0, -s * 0.38), s * 0.12, Color("#b8862a"))
			"lock":
				draw_arc(c + Vector2(0, -s * 0.15), s * 0.45, PI, TAU, 20, Color("#9aa3ad"), s * 0.16, true)
				DrawUtil.shape(self, DrawUtil.rounded_rect(Rect2(c - Vector2(s * 0.7, s * 0.15), Vector2(s * 1.4, s)), 10), Color("#e8b84a"), Color("#a87a22"), 3.0)
				draw_circle(c + Vector2(0, s * 0.32), s * 0.12, Color("#a87a22"))
			"library":
				var colors := [Color("#f28b82"), Color("#8ec5f0"), Color("#7fd1ae"), Color("#f6c85f")]
				for i in 4:
					var br := Rect2(c.x - s * 0.9 + i * s * 0.46, c.y - s * (0.55 + 0.08 * (i % 2)), s * 0.38, s * (1.1 + 0.08 * (i % 2)))
					DrawUtil.shape(self, DrawUtil.rounded_rect(br, 4), colors[i], (colors[i] as Color).darkened(0.35), 2.0)

	var _cx := 0.0    # x to center text on (set per room while drawing)

	func _center(font: Font, s: String, cy: float, fs: int, col: Color) -> void:
		var tw := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var cx := _cx if _cx > 0.0 else size.x / 2.0
		draw_string(font, Vector2(cx - tw / 2.0, cy + fs * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


var _parade: Array[GuestAvatar] = []
var _floor_y := 0.0
var _sheet: Control


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# Fits a 16:9 phone; shorter screens scroll.
	var scroll := DragScroll.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(scroll)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 0)
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(root)

	var top_pad := Control.new()
	top_pad.custom_minimum_size.y = 110
	root.add_child(top_pad)
	var title := Label.new()
	title.text = Branding.GAME_TITLE
	title.add_theme_font_override("font", UiTheme.title_font)
	title.add_theme_font_size_override("font_size", 120)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(title)
	var sub := Label.new()
	sub.text = "test version"
	sub.add_theme_color_override("font_color", Palette.INK_SOFT)
	sub.add_theme_font_size_override("font_size", 38)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(sub)

	var parade_space := Control.new()
	parade_space.custom_minimum_size.y = 270
	parade_space.name = "Parade"
	root.add_child(parade_space)

	root.add_child(_daily_card())
	var gap := Control.new()
	gap.custom_minimum_size.y = 24
	root.add_child(gap)

	var inn := InnView.new()
	inn.scroll = scroll
	inn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inn.room_tapped.connect(_open_room)
	inn.resized.connect(inn.queue_redraw)
	root.add_child(inn)

	var footer := Label.new()
	footer.text = "v%s" % Branding.VERSION
	footer.add_theme_color_override("font_color", Palette.INK_SOFT)
	footer.add_theme_font_size_override("font_size", 30)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(footer)
	var bottom_pad := Control.new()
	bottom_pad.custom_minimum_size.y = 40
	root.add_child(bottom_pad)

	var gear := IconButton.new("gear", 110)
	gear.position = Vector2(get_viewport_rect().size.x - 30 - 110, 40)
	gear.pressed.connect(_open_settings)
	add_child(gear)

	# Avatars float freely inside the parade space (a plain Control, so it doesn't lay them out).
	for id in ["barnacle", "smokey", "bob", "count", "chilly"]:
		var a := GuestAvatar.new()
		a.setup({"id": id})
		a.size = Vector2(160, 160)
		a.pivot_offset = Vector2(80, 147)
		parade_space.add_child(a)
		_parade.append(a)
	parade_space.resized.connect(_layout_parade)
	_layout_parade.call_deferred()
	# The wall/floor behind the parade is drawn here, so it follows the list when it scrolls.
	scroll.get_v_scroll_bar().value_changed.connect(func(_v): _layout_parade())
	scroll.track_buttons.call_deferred()
	var timer := Timer.new()
	timer.wait_time = 3.0   # each hop draws frames; idle menus should mostly sleep (battery)
	timer.autostart = true
	timer.timeout.connect(_hop_someone)
	if Game.debug_args.has("room"):
		_open_room.call_deferred(Game.debug_args["room"])
	if Game.debug_args.has("settings"):
		_open_settings.call_deferred()
	add_child(timer)


func on_back() -> void:
	if _sheet and is_instance_valid(_sheet):
		_sheet.queue_free()
		_sheet = null
	else:
		get_tree().quit()


# --- Daily ------------------------------------------------------------------------------

func _daily_card() -> Control:
	var center := CenterContainer.new()
	var btn := Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(840, 150)
	var done := Game.daily_done()
	var streak := Game.daily_streak()
	var room := Game.room_name(Game.daily_type())
	# Only characters the bundled fonts have (no "✓": it would depend on the phone's fallback font).
	btn.text = ("Daily puzzle: %s — solved!" % room) if done else ("Daily puzzle: %s" % room)
	if streak > 0:
		btn.text += "\n%d day streak!" % streak
	btn.add_theme_font_size_override("font_size", 44)
	if done:
		var sb := UiTheme.rounded_box(Palette.GOOD, 34)
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", sb)
	btn.pressed.connect(Game.start_daily)
	center.add_child(btn)
	return center


# --- Room sheet ---------------------------------------------------------------------------

func _overlay() -> Control:
	if _sheet and is_instance_valid(_sheet):
		_sheet.queue_free()
	var dim := ColorRect.new()
	dim.color = Color(Palette.INK, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			dim.queue_free())
	add_child(dim)
	_sheet = dim
	return dim


func _panel(dim: Control) -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.add_child(center)
	var panel := PanelContainer.new()
	var sb := UiTheme.rounded_box(Palette.CARD, 48, 4, Palette.CARD_EDGE)
	sb.content_margin_left = 30
	sb.content_margin_right = 30
	sb.content_margin_top = 30
	sb.content_margin_bottom = 28
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	# A sheet taller than the screen (short phones, big rooms) scrolls instead of spilling off.
	var scroll := DragScroll.new()
	panel.add_child(scroll)
	var pad := MarginContainer.new()   # the list clips: keep button shadows inside it
	for side in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, 10)
	pad.add_theme_constant_override("margin_bottom", 12)
	scroll.add_child(pad)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 22)
	pad.add_child(box)
	pad.minimum_size_changed.connect(func():
		# Room above and below for the camera hole / gesture bar (and the panel's own margins).
		var m := pad.get_combined_minimum_size()
		scroll.custom_minimum_size = Vector2(m.x, minf(m.y, get_viewport_rect().size.y - 360.0)))
	scroll.track_buttons.call_deferred()
	return box


func _open_room(type: String) -> void:
	var box := _panel(_overlay())
	var t := Label.new()
	t.text = Game.room_name(type)
	t.add_theme_font_override("font", UiTheme.title_font)
	t.add_theme_font_size_override("font_size", 64)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	var blurb := Label.new()
	blurb.text = Game.ROOMS[type]["blurb"]
	blurb.add_theme_color_override("font_color", Palette.INK_SOFT)
	blurb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(blurb)
	# Bigger rooms get five smaller tiles per row, so the sheet still fits a 16:9 phone.
	var count := Game.pack(type).size()
	var big := count > 16
	var grid := GridContainer.new()
	grid.columns = 5 if big else 4
	grid.add_theme_constant_override("h_separation", 18 if big else 24)
	grid.add_theme_constant_override("v_separation", 18 if big else 24)
	box.add_child(grid)
	for i in count:
		var tile := LevelTile.new(i + 1, Game.stars(type, i), not Game.is_unlocked(type, i), Vector2(168, 184) if big else Vector2(196, 210))
		tile.pressed.connect(Game.goto_level.bind(type, i))
		grid.add_child(tile)
	box.add_child(_close_button())


func _close_button() -> Button:
	var close := Button.new()
	close.text = "Close"
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(300, 120)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(func():
		if _sheet:
			_sheet.queue_free()
			_sheet = null)
	return close


# --- Settings ---------------------------------------------------------------------------------

func _open_settings() -> void:
	var box := _panel(_overlay())
	var t := Label.new()
	t.text = "Settings"
	t.add_theme_font_override("font", UiTheme.title_font)
	t.add_theme_font_size_override("font_size", 64)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	box.add_child(_toggle("Sound", Game.sound_on, Game.set_sound))
	box.add_child(_toggle("Music", Game.music_on, Game.set_music))
	box.add_child(_toggle("Vibration", Game.haptics_on, func(on: bool):
		Game.set_haptics(on)
		Game.buzz(25)))
	# Reset needs a second tap: no pop-up dialogs, and no accidents.
	var reset := Button.new()
	reset.text = "Reset progress"
	reset.focus_mode = Control.FOCUS_NONE
	reset.custom_minimum_size = Vector2(560, 120)
	reset.add_theme_stylebox_override("normal", UiTheme.rounded_box(Palette.BAD, 34))
	reset.add_theme_stylebox_override("hover", UiTheme.rounded_box(Palette.BAD, 34))
	var armed := [false]
	reset.pressed.connect(func():
		if not armed[0]:
			armed[0] = true
			reset.text = "Tap again to erase all stars"
		else:
			Game.reset_progress()
			Game.goto_menu())
	box.add_child(reset)
	var about := Label.new()
	about.text = "%s v%s (test version)\nMade with Godot Engine (MIT license).\nFonts: Nunito and Fredoka (SIL Open Font License)." % [Branding.GAME_TITLE, Branding.VERSION]
	about.add_theme_color_override("font_color", Palette.INK_SOFT)
	about.add_theme_font_size_override("font_size", 28)
	about.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(about)
	box.add_child(_close_button())


## "Sound: On" style switch button.
func _toggle(what: String, getter: Callable, setter: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(560, 110)
	var card := UiTheme.rounded_box(Palette.CARD, 34, 4, Palette.ACCENT)
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, card)
	for c in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, Palette.ACCENT)
	var label := func(): b.text = "%s: %s" % [what, "On" if getter.call() else "Off"]
	label.call()
	b.pressed.connect(func():
		setter.call(not getter.call())
		label.call())
	return b


# --- Parade --------------------------------------------------------------------------------------

func _layout_parade() -> void:
	var space: Control = _parade[0].get_parent()
	_floor_y = space.global_position.y + space.size.y - 30
	var n := _parade.size()
	var gap := 172.0
	var x0 := space.size.x / 2.0 - gap * (n - 1) / 2.0
	for i in n:
		_parade[i].position = Vector2(x0 + gap * i - 80, space.size.y - 30 - 147)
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
	var fy := _floor_y if _floor_y > 0 else size.y * 0.3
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
