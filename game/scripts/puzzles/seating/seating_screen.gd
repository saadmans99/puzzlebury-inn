extends Control
## Seating puzzle screen: room, wish cards, drag-and-drop guests, hints, win.
## Everything is built in code; the .tscn only holds this script.


## Small round status marker shown next to each wish.
class StatusDot:
	extends Control
	var status: SeatingPuzzle.Status = SeatingPuzzle.Status.PENDING:
		set(v):
			if v != status:
				status = v
				queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(40, 40)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size / 2.0
		var r := 15.0
		match status:
			SeatingPuzzle.Status.OK:
				draw_circle(c, r, Palette.GOOD)
				draw_polyline(PackedVector2Array([c + Vector2(-7, 0), c + Vector2(-2, 6), c + Vector2(8, -6)]), Color.WHITE, 4.0, true)
			SeatingPuzzle.Status.BROKEN:
				draw_circle(c, r, Palette.BAD)
				draw_line(c + Vector2(-6, -6), c + Vector2(6, 6), Color.WHITE, 4.0, true)
				draw_line(c + Vector2(6, -6), c + Vector2(-6, 6), Color.WHITE, 4.0, true)
			_:
				draw_arc(c, r - 2, 0, TAU, 24, Palette.PENDING, 4.0, true)


const SIDE := 30.0
const FIRE_W := 128.0

var puzzle: SeatingPuzzle
var pos := PackedInt32Array()       # seat per guest, -1 = waiting on the rug
var hints_used := 0
var solved := false

var room: RoomView
var token_layer: Control
var tokens: Array[GuestAvatar] = []
var top_bar: HBoxContainer
var cards_scroll: ScrollContainer
var cards_box: VBoxContainer
var card_of := {}          # guest -> PanelContainer
var card_style := {}       # guest -> StyleBoxFlat
var rule_rows: Array = []  # per rule: StatusDot
var toast: PanelContainer
var toast_label: Label

var _T := 180.0            # guest token size
var _tray_slots: Array[Vector2] = []
var _drag := -1
var _drag_offset := Vector2.ZERO
var _press_pos := Vector2.ZERO
var _moved := false
var _moods: Array = []
var _toast_tween: Tween
var _hint_tween: Tween
var _tip_showing := false


func _ready() -> void:
	puzzle = SeatingPuzzle.from_dict(Game.levels[Game.current])
	pos = puzzle.empty_assignment()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	room = RoomView.new()
	room.puzzle = puzzle
	room.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(room)
	_build_top_bar()
	_build_cards()
	token_layer = Control.new()
	token_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	token_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(token_layer)
	for g in puzzle.guest_count():
		var t := GuestAvatar.new()
		t.setup(puzzle.guests[g])
		token_layer.add_child(t)
		tokens.append(t)
		_moods.append(GuestAvatar.Mood.NEUTRAL)
	_build_toast()

	resized.connect(_layout)
	_layout.call_deferred()
	_refresh(false)
	if puzzle.tip != "":
		_tip_showing = true
		_show_toast.call_deferred(puzzle.tip, 0.0)
	if Game.debug_args.has("solve"):
		_debug_solve.call_deferred()


func on_back() -> void:
	Game.goto_menu()


# --- Building ----------------------------------------------------------------

func _build_top_bar() -> void:
	top_bar = HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 20)
	add_child(top_bar)
	var back := IconButton.new("back")
	back.pressed.connect(on_back)
	top_bar.add_child(back)
	var title := Label.new()
	title.text = "Dining Room %d" % (Game.current + 1)
	title.add_theme_font_override("font", UiTheme.title_font)
	title.add_theme_font_size_override("font_size", 56)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(title)
	var restart := IconButton.new("restart")
	restart.pressed.connect(_on_restart)
	top_bar.add_child(restart)
	var hint := IconButton.new("hint")
	hint.pressed.connect(_on_hint)
	top_bar.add_child(hint)


func _build_cards() -> void:
	cards_scroll = ScrollContainer.new()
	cards_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(cards_scroll)
	cards_box = VBoxContainer.new()
	cards_box.add_theme_constant_override("separation", 12)
	cards_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards_scroll.add_child(cards_box)

	rule_rows.resize(puzzle.rules.size())
	var text_w := get_viewport_rect().size.x - SIDE * 2 - 76 - 40 - 70
	for g in puzzle.guest_count():
		var mine := []
		for i in puzzle.rules.size():
			if puzzle.rules[i]["a"] == g:
				mine.append(i)
		if mine.is_empty():
			continue
		var card := PanelContainer.new()
		var sb := (get_theme_stylebox("panel", "PanelContainer") as StyleBoxFlat).duplicate() as StyleBoxFlat
		sb.content_margin_left = 16
		sb.content_margin_right = 20
		sb.content_margin_top = 10
		sb.content_margin_bottom = 10
		card.add_theme_stylebox_override("panel", sb)
		card.gui_input.connect(_on_card_input.bind(g))
		cards_box.add_child(card)
		card_of[g] = card
		card_style[g] = sb

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(row)
		var face := GuestAvatar.new()
		face.setup(puzzle.guests[g])
		face.custom_minimum_size = Vector2(76, 76)
		face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(face)
		var lines := VBoxContainer.new()
		lines.add_theme_constant_override("separation", 2)
		lines.alignment = BoxContainer.ALIGNMENT_CENTER
		lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(lines)
		for i in mine:
			var line := HBoxContainer.new()
			line.add_theme_constant_override("separation", 10)
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lines.add_child(line)
			var dot := StatusDot.new()
			dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.add_child(dot)
			rule_rows[i] = dot
			var text := RichTextLabel.new()
			text.bbcode_enabled = true
			text.fit_content = true
			text.scroll_active = false
			text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			text.custom_minimum_size = Vector2(text_w, 0)
			text.mouse_filter = Control.MOUSE_FILTER_IGNORE
			text.add_theme_font_size_override("normal_font_size", 36)
			text.add_theme_font_size_override("bold_font_size", 36)
			text.text = puzzle.rule_text(puzzle.rules[i], _name_bb)
			line.add_child(text)


func _name_bb(g: int, n: String) -> String:
	var col: Color = (puzzle.guests[g]["color"] as Color).darkened(0.42)
	return "[b][color=#%s]%s[/color][/b]" % [col.to_html(false), n]


func _build_toast() -> void:
	toast = PanelContainer.new()
	var sb := UiTheme.rounded_box(Color(Palette.INK, 0.92), 36)
	sb.content_margin_left = 34
	sb.content_margin_right = 34
	sb.content_margin_top = 16
	sb.content_margin_bottom = 18
	toast.add_theme_stylebox_override("panel", sb)
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.modulate.a = 0.0
	toast_label = Label.new()
	toast_label.add_theme_color_override("font_color", Color.WHITE)
	toast_label.add_theme_font_size_override("font_size", 36)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast.add_child(toast_label)
	add_child(toast)


# --- Layout ------------------------------------------------------------------

func _safe_insets() -> Vector2:
	# On desktop the "safe area" is in multi-monitor desktop coordinates; only phones need it.
	var win := get_window().size
	if not OS.has_feature("mobile") or win.y <= 0:
		return Vector2(24, 24)
	var safe := DisplayServer.get_display_safe_area()
	var k := size.y / float(win.y)
	var top := clampf(safe.position.y * k + 8.0, 24.0, 200.0)
	var bottom := clampf((win.y - safe.end.y) * k + 8.0, 24.0, 160.0)
	return Vector2(top, bottom)


func _layout() -> void:
	var W := size.x
	var H := size.y
	if W <= 0 or H <= 0:
		return
	var inset := _safe_insets()
	var cols := puzzle.cols
	var fire := str(puzzle.layout_spec.get("fire", ""))
	var n := puzzle.guest_count()

	var y := inset.x
	top_bar.position = Vector2(SIDE, y)
	top_bar.size = Vector2(W - SIDE * 2, 120)
	y += 140

	# Horizontal: table between optional fireplace and the screen edges.
	var x0 := SIDE + (FIRE_W + 24 if fire == "left" else 0.0)
	var x1 := W - SIDE - (FIRE_W + 24 if fire == "right" else 0.0)
	var sx := minf((x1 - x0) / cols, 270.0)
	_T = minf(minf(sx * 0.86, (W - SIDE * 2 - 30) / n * 0.96), 205.0)
	var T := _T
	room.token_size = T
	var table_x := (x0 + x1) / 2.0 - sx * cols / 2.0

	# Vertical budget, bottom up: tray, room scene, then the wish cards get what is left.
	var tray_h := T * 1.16 + 70
	var tray := Rect2(SIDE, H - inset.y - 8 - tray_h, W - SIDE * 2, tray_h)
	var window_h := T * 0.95
	var table_h := T * (0.85 if puzzle.rows == 2 else 0.5)
	var scene_h := window_h + 40 + T * 0.45 + table_h + (T * 0.62 + 30 if puzzle.rows == 2 else 30.0) + 20
	var cards_max := tray.position.y - scene_h - 16 - y
	var cards_h := minf(cards_box.get_combined_minimum_size().y, maxf(cards_max, 160.0))
	cards_scroll.position = Vector2(SIDE, y)
	cards_scroll.size = Vector2(W - SIDE * 2, cards_h)
	cards_box.custom_minimum_size.x = W - SIDE * 2

	var board_top := y + cards_h + 16
	var extra := maxf(0.0, tray.position.y - board_top - scene_h)
	var wy := board_top + extra * 0.3
	room.wall_bottom = wy + window_h + 40
	var row0_y := room.wall_bottom + T * 0.45
	var table := Rect2(table_x + 10, row0_y + T * 0.05, sx * cols - 20, table_h)
	var row1_y := table.end.y + T * 0.62
	room.table_rect = table

	room.seat_points.clear()
	for cell in puzzle.seat_cells:
		var sxp := table_x + sx * (cell.x + 0.5)
		room.seat_points.append(Vector2(sxp, row0_y if cell.y == 0 else row1_y))

	room.window_rects.clear()
	var ww := minf(sx * 0.66, 190.0)
	for col in puzzle.layout_spec.get("windows", []):
		var cx := table_x + sx * (int(col) + 0.5)
		room.window_rects.append(Rect2(cx - ww / 2, wy + 6, ww, window_h - 20))
	if fire != "":
		var fx := SIDE if fire == "left" else W - SIDE - FIRE_W
		var fh := T * 1.25
		room.fire_rect = Rect2(fx, room.wall_bottom + 24 - fh, FIRE_W, fh)
	else:
		room.fire_rect = Rect2()

	room.tray_rect = tray
	_tray_slots.clear()
	var slot_w := tray.size.x / n
	for g in n:
		_tray_slots.append(Vector2(tray.position.x + slot_w * (g + 0.5), tray.end.y - T * 0.12 - 12))

	for t in tokens:
		t.size = Vector2(T, T)
		t.pivot_offset = Vector2(T / 2, T * 0.92)
	# A wrapping label needs a fixed width, or it measures itself one word per line.
	toast_label.custom_minimum_size.x = minf(W - SIDE * 4, 900) - 68
	toast.reset_size()
	_place_toast()
	_place_tokens(false)
	room.queue_redraw()


func _place_toast() -> void:
	toast.position = Vector2((size.x - toast.size.x) / 2.0, room.tray_rect.position.y - toast.size.y * 0.5)


func _anchor(g: int) -> Vector2:
	return room.seat_points[pos[g]] if pos[g] >= 0 else _tray_slots[g]


func _token_pos_for(anchor: Vector2) -> Vector2:
	return anchor - Vector2(_T / 2, _T * 0.92)


func _place_tokens(animated: bool) -> void:
	for g in tokens.size():
		if g == _drag:
			continue
		var target := _token_pos_for(_anchor(g))
		var t := tokens[g]
		# Lower guests draw in front of higher ones.
		t.z_index = clampi(int(_anchor(g).y / 10.0), 0, 3000)
		if animated:
			var tw := t.create_tween()
			tw.tween_property(t, "position", target, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			t.position = target


# --- Input -------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if solved:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_on_press(event.position)
		elif _drag >= 0:
			_on_release(event.position)
		accept_event()
	elif event is InputEventMouseMotion and _drag >= 0:
		_on_drag(event.position)
		accept_event()


func _token_hit(p: Vector2) -> int:
	var best := -1
	var best_z := -100000
	for g in tokens.size():
		var t := tokens[g]
		var body := Rect2(t.position + Vector2(_T * 0.08, _T * 0.18), Vector2(_T * 0.84, _T * 0.8))
		if body.has_point(p) and t.z_index > best_z:
			best = g
			best_z = t.z_index
	return best


func _on_press(p: Vector2) -> void:
	var g := _token_hit(p)
	if g < 0:
		return
	_drag = g
	_moved = false
	_press_pos = p
	var t := tokens[g]
	_drag_offset = t.position - p
	t.z_index = 3500
	t.create_tween().tween_property(t, "scale", Vector2(1.12, 1.12), 0.1)
	Game.buzz(8)


func _on_drag(p: Vector2) -> void:
	if not _moved and p.distance_to(_press_pos) > 14.0:
		_moved = true
	if _moved:
		var t := tokens[_drag]
		t.position = p + _drag_offset
		room.hover_seat = _seat_at(t.position + Vector2(_T / 2, _T * 0.92))


func _on_release(_p: Vector2) -> void:
	var g := _drag
	var t := tokens[g]
	_drag = -1
	room.hover_seat = -1
	t.create_tween().tween_property(t, "scale", Vector2.ONE, 0.12)
	if not _moved:
		_place_tokens(true)
		_on_guest_tapped(g)
		return
	var s := _seat_at(t.position + Vector2(_T / 2, _T * 0.92))
	if s >= 0:
		var occ := puzzle.occupancy(pos)
		var other := occ[s]
		if other >= 0 and other != g:
			pos[other] = pos[g]     # swap (goes to the rug if g came from it)
		pos[g] = s
	else:
		pos[g] = -1
	_after_move()


func _seat_at(p: Vector2) -> int:
	var best := -1
	var best_d := _T * 0.6
	for i in room.seat_points.size():
		var d := room.seat_points[i] - p
		var dist := Vector2(d.x, d.y * 1.4).length()
		if dist < best_d:
			best = i
			best_d = dist
	return best


func _on_guest_tapped(g: int) -> void:
	_hop(g)
	if card_of.has(g):
		cards_scroll.ensure_control_visible(card_of[g])
		_flash_card(g)


func _on_card_input(event: InputEvent, g: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_hop(g)
		_flash_card(g)


# --- State -------------------------------------------------------------------

func _after_move() -> void:
	if _tip_showing:
		_tip_showing = false
		_hide_toast()
	_clear_hint()
	_refresh(true)
	_place_tokens(true)
	Game.buzz(14)
	if puzzle.is_solved(pos):
		_win()


func _refresh(animate: bool) -> void:
	var occ := puzzle.occupancy(pos)
	var broken := {}
	var pending := {}
	for i in puzzle.rules.size():
		var st := puzzle.rule_status(puzzle.rules[i], pos, occ)
		rule_rows[i].status = st
		var a: int = puzzle.rules[i]["a"]
		if st == SeatingPuzzle.Status.BROKEN:
			broken[a] = true
		elif st == SeatingPuzzle.Status.PENDING:
			pending[a] = true
	for g in tokens.size():
		var m := GuestAvatar.Mood.NEUTRAL
		if pos[g] >= 0:
			if broken.has(g):
				m = GuestAvatar.Mood.SAD
			elif not pending.has(g):
				m = GuestAvatar.Mood.HAPPY
		if animate and m != _moods[g]:
			if m == GuestAvatar.Mood.SAD:
				_shake(g)
			elif m == GuestAvatar.Mood.HAPPY:
				_hop(g)
		_moods[g] = m
		tokens[g].mood = m


func _on_restart() -> void:
	if solved:
		return
	pos = puzzle.empty_assignment()
	_clear_hint()
	_refresh(false)
	_place_tokens(true)


# --- Hints -------------------------------------------------------------------

## Escalating help that never solves the puzzle outright:
## 1) point at a broken wish, 2) point at someone in a wrong seat, 3) show one correct seat.
func _on_hint() -> void:
	if solved:
		return
	hints_used += 1
	_clear_hint()
	var occ := puzzle.occupancy(pos)
	for i in puzzle.rules.size():
		if puzzle.rule_status(puzzle.rules[i], pos, occ) == SeatingPuzzle.Status.BROKEN:
			var a: int = puzzle.rules[i]["a"]
			_shake(a)
			_flash_card(a)
			cards_scroll.ensure_control_visible(card_of[a])
			_show_toast("%s isn't happy with that." % puzzle.guests[a]["name"], 2.8)
			return
	for g in pos.size():
		if pos[g] >= 0 and pos[g] != puzzle.solution[g]:
			_shake(g)
			tokens[g].glow = true
			_show_toast("%s is in the wrong seat." % puzzle.guests[g]["name"], 2.8)
			return
	var pick := -1
	var best := -1
	for g in pos.size():
		if pos[g] < 0:
			var weight := 0
			for r in puzzle.rules:
				if r["a"] == g or r["b"] == g:
					weight += 1
			if weight > best:
				best = weight
				pick = g
	if pick < 0:
		return
	tokens[pick].glow = true
	_hop(pick)
	room.hint_seat = puzzle.solution[pick]
	room.hint_color = puzzle.guests[pick]["color"]
	_hint_tween = create_tween().set_loops()
	_hint_tween.tween_property(room, "hint_pulse", 1.0, 0.5).set_trans(Tween.TRANS_SINE)
	_hint_tween.tween_property(room, "hint_pulse", 0.0, 0.5).set_trans(Tween.TRANS_SINE)
	_show_toast("%s belongs on the glowing seat." % puzzle.guests[pick]["name"], 3.5)


func _clear_hint() -> void:
	if _hint_tween:
		_hint_tween.kill()
		_hint_tween = null
	room.hint_seat = -1
	room.queue_redraw()
	for t in tokens:
		t.glow = false


# --- Feedback ----------------------------------------------------------------

func _hop(g: int) -> void:
	var t := tokens[g]
	var tw := t.create_tween()
	tw.tween_property(t, "scale", Vector2(0.92, 1.1), 0.09)
	tw.tween_property(t, "scale", Vector2(1.06, 0.95), 0.09)
	tw.tween_property(t, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _shake(g: int) -> void:
	var t := tokens[g]
	var tw := t.create_tween()
	for a in [0.12, -0.12, 0.08, -0.06, 0.0]:
		tw.tween_property(t, "rotation", a, 0.06)


func _flash_card(g: int) -> void:
	if not card_style.has(g):
		return
	var sb: StyleBoxFlat = card_style[g]
	var col: Color = (puzzle.guests[g]["color"] as Color).darkened(0.15)
	sb.border_color = col
	sb.set_border_width_all(6)
	var card: PanelContainer = card_of[g]
	card.queue_redraw()
	get_tree().create_timer(1.3).timeout.connect(func():
		sb.border_color = Palette.CARD_EDGE
		sb.set_border_width_all(3)
		if is_instance_valid(card):
			card.queue_redraw())


func _show_toast(text: String, seconds: float) -> void:
	toast_label.text = text
	toast.reset_size()
	_place_toast()
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(toast, "modulate:a", 1.0, 0.18)
	if seconds > 0.0:
		_toast_tween.tween_interval(seconds)
		_toast_tween.tween_property(toast, "modulate:a", 0.0, 0.3)


func _hide_toast() -> void:
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(toast, "modulate:a", 0.0, 0.2)


# --- Win ---------------------------------------------------------------------

func _win() -> void:
	solved = true
	_hide_toast()
	var s := 3 if hints_used == 0 else (2 if hints_used == 1 else 1)
	Game.record_result(Game.current, s)
	Game.buzz(40)
	for g in tokens.size():
		var t := tokens[g]
		t.mood = GuestAvatar.Mood.HAPPY
		# Use the seat position, not t.position: the guest may still be sliding into place.
		var base := _token_pos_for(_anchor(g))
		var tw := t.create_tween()
		tw.tween_interval(0.25 + g * 0.07)
		tw.tween_property(t, "position:y", base.y - 46, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(t, "position:y", base.y, 0.22).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	add_child(Confetti.new())
	await get_tree().create_timer(1.0).timeout
	_show_win_panel(s)


func _show_win_panel(s: int) -> void:
	var dim := ColorRect.new()
	dim.color = Color(Palette.INK, 0.0)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	dim.create_tween().tween_property(dim, "color:a", 0.35, 0.25)

	var panel := PanelContainer.new()
	var sb := UiTheme.rounded_box(Palette.CARD, 48, 4, Palette.CARD_EDGE)
	sb.content_margin_left = 56
	sb.content_margin_right = 56
	sb.content_margin_top = 44
	sb.content_margin_bottom = 48
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 26)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(box)

	var title := Label.new()
	title.text = "Everyone's happy!"
	title.add_theme_font_override("font", UiTheme.title_font)
	title.add_theme_font_size_override("font_size", 74)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var stars := StarRow.new(110)
	stars.filled = s
	stars.pops = [0.0, 0.0, 0.0]
	stars.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(stars)
	var note := Label.new()
	note.text = "Solved without hints!" if hints_used == 0 else ("Hints used: %d" % hints_used)
	note.add_theme_color_override("font_color", Palette.INK_SOFT)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(note)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 28)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(buttons)
	var levels_btn := Button.new()
	levels_btn.text = "Levels"
	levels_btn.custom_minimum_size = Vector2(300, 128)
	levels_btn.add_theme_stylebox_override("normal", UiTheme.rounded_box(Palette.CARD, 34, 4, Palette.ACCENT))
	levels_btn.add_theme_stylebox_override("pressed", UiTheme.rounded_box(Palette.CARD.darkened(0.06), 34, 4, Palette.ACCENT))
	levels_btn.add_theme_stylebox_override("hover", UiTheme.rounded_box(Palette.CARD, 34, 4, Palette.ACCENT))
	for c in ["font_color", "font_pressed_color", "font_hover_color"]:
		levels_btn.add_theme_color_override(c, Palette.ACCENT)
	levels_btn.pressed.connect(Game.goto_menu)
	buttons.add_child(levels_btn)
	if Game.has_next():
		var next_btn := Button.new()
		next_btn.text = "Next"
		next_btn.custom_minimum_size = Vector2(300, 128)
		next_btn.pressed.connect(func(): Game.goto_level(Game.current + 1))
		buttons.add_child(next_btn)
	else:
		var done := Label.new()
		done.text = "That's every room for now!"
		done.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(done)

	panel.reset_size()
	panel.position = (size - panel.size) / 2.0
	panel.pivot_offset = panel.size / 2.0
	panel.scale = Vector2(0.85, 0.85)
	panel.modulate.a = 0.0
	var tw := panel.create_tween().set_parallel()
	tw.tween_property(panel, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "modulate:a", 1.0, 0.2)
	var st := stars.create_tween()
	st.tween_interval(0.3)
	for i in 3:
		st.tween_method(stars.set_pop.bind(i), 0.0, 1.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if i < s:
			st.tween_callback(Game.buzz.bind(10))


func _debug_solve() -> void:
	await get_tree().process_frame
	pos = puzzle.solution.duplicate()
	_after_move()
