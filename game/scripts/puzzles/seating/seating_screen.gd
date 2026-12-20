extends Control
## Seating puzzle screen: room, guest cards, drag-and-drop guests, hints, win.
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
const FREE_HINTS := 3

var puzzle: SeatingPuzzle
var pos := PackedInt32Array()       # seat per guest, -1 = waiting on the rug
var hints_used := 0
var solved := false

var room: RoomView
var token_layer: Control
var tokens: Array[GuestAvatar] = []
var top_bar: HBoxContainer
var hint_btn: IconButton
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
	if Game.debug_args.has("hint"):
		_debug_hints.call_deferred(int(Game.debug_args["hint"]))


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
	hint_btn = IconButton.new("hint")
	hint_btn.badge = str(FREE_HINTS)
	hint_btn.pressed.connect(_on_hint)
	top_bar.add_child(hint_btn)


## One card per guest with wishes (name, trait tags, wishes + reasons);
## guests without wishes share a compact row of chips so traits stay visible.
func _build_cards() -> void:
	cards_scroll = ScrollContainer.new()
	cards_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(cards_scroll)
	cards_box = VBoxContainer.new()
	cards_box.add_theme_constant_override("separation", 10)
	cards_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards_scroll.add_child(cards_box)

	rule_rows.resize(puzzle.rules.size())
	var width := get_viewport_rect().size.x - SIDE * 2
	var text_w := width - 84 - 40 - 64
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 10)
	chips.add_theme_constant_override("v_separation", 10)

	for g in puzzle.guest_count():
		var mine := []
		for i in puzzle.rules.size():
			if puzzle.rules[i]["a"] == g:
				mine.append(i)
		var card := PanelContainer.new()
		var sb := (get_theme_stylebox("panel", "PanelContainer") as StyleBoxFlat).duplicate() as StyleBoxFlat
		sb.content_margin_left = 14
		sb.content_margin_right = 18
		sb.content_margin_top = 6
		sb.content_margin_bottom = 8
		card.add_theme_stylebox_override("panel", sb)
		card.gui_input.connect(_on_card_input.bind(g))
		card_of[g] = card
		card_style[g] = sb

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(row)
		var face := GuestAvatar.new()
		face.setup(puzzle.guests[g])
		var face_size := 76.0 if not mine.is_empty() else 60.0
		face.custom_minimum_size = Vector2(face_size, face_size)
		face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(face)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 0)
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(col)
		col.add_child(_name_row(g))
		for i in mine:
			var line := HBoxContainer.new()
			line.add_theme_constant_override("separation", 8)
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			col.add_child(line)
			var dot := StatusDot.new()
			dot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			line.add_child(dot)
			rule_rows[i] = dot
			var text := RichTextLabel.new()
			text.bbcode_enabled = true
			text.fit_content = true
			text.scroll_active = false
			text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			text.custom_minimum_size = Vector2(text_w, 0)
			text.mouse_filter = Control.MOUSE_FILTER_IGNORE
			text.add_theme_font_size_override("normal_font_size", 32)
			text.add_theme_font_size_override("bold_font_size", 32)
			var r: Dictionary = puzzle.rules[i]
			var s := puzzle.rule_text(r, _name_bb, false, _trait_bb)
			if r["why"] != "":
				s += " [color=#%s]%s[/color]" % [Palette.INK_SOFT.to_html(false), "(" + r["why"] + ")"]
			text.text = s
			line.add_child(text)
		if mine.is_empty():
			chips.add_child(card)
		else:
			cards_box.add_child(card)
	if chips.get_child_count() > 0:
		cards_box.add_child(chips)


func _name_row(g: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name := Label.new()
	name.text = puzzle.guests[g]["name"]
	name.add_theme_font_override("font", UiTheme.bold_font)
	name.add_theme_font_size_override("font_size", 32)
	name.add_theme_color_override("font_color", Cast.ink(puzzle.guests[g]["id"]))
	row.add_child(name)
	for t in puzzle.guests[g]["traits"]:
		row.add_child(_trait_pill(t))
	return row


func _trait_pill(t: String) -> PanelContainer:
	var info: Dictionary = Cast.TRAITS[t]
	var pill := PanelContainer.new()
	var sb := UiTheme.rounded_box((info["color"] as Color).lightened(0.78), 20, 2, (info["color"] as Color).lightened(0.35))
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 0
	sb.content_margin_bottom = 2
	pill.add_theme_stylebox_override("panel", sb)
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = info["label"]
	l.add_theme_font_size_override("font_size", 26)
	l.add_theme_color_override("font_color", (info["color"] as Color).darkened(0.35))
	pill.add_child(l)
	return pill


func _name_bb(g: int, n: String) -> String:
	return "[b][color=#%s]%s[/color][/b]" % [Cast.ink(puzzle.guests[g]["id"]).to_html(false), n]


func _trait_bb(t: String) -> String:
	return "[b][color=#%s]%s[/color][/b]" % [(Cast.TRAITS[t]["color"] as Color).darkened(0.3).to_html(false), t]


func _build_toast() -> void:
	toast = PanelContainer.new()
	var sb := UiTheme.rounded_box(Color(Palette.INK, 0.94), 36)
	sb.content_margin_left = 34
	sb.content_margin_right = 34
	sb.content_margin_top = 16
	sb.content_margin_bottom = 18
	toast.add_theme_stylebox_override("panel", sb)
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.modulate.a = 0.0
	toast.z_index = 4000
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
	var tray_rows := 2 if n >= 7 else 1
	var per_row := ceili(float(n) / tray_rows)

	var y := inset.x
	top_bar.position = Vector2(SIDE, y)
	top_bar.size = Vector2(W - SIDE * 2, 120)
	y += 140

	# Horizontal: table between the optional fireplace and the screen edges.
	var x0 := SIDE + (FIRE_W + 24 if fire == "left" else 0.0)
	var x1 := W - SIDE - (FIRE_W + 24 if fire == "right" else 0.0)
	var sx := minf((x1 - x0) / cols, 270.0)
	_T = minf(minf(sx * 0.86, (W - SIDE * 2 - 30) / per_row * 0.96), 205.0)
	var T := _T
	room.token_size = T
	room.seat_spacing = sx
	var table_x := (x0 + x1) / 2.0 - sx * cols / 2.0

	# Vertical budget, bottom up: tray, room scene, then the guest cards get what is left.
	var tray_h := T * 1.04 * tray_rows + 60
	var tray := Rect2(SIDE, H - inset.y - 8 - tray_h, W - SIDE * 2, tray_h)
	var window_h := T * 0.95
	var table_h := T * (0.85 if puzzle.rows == 2 else 0.5)
	var scene_h := window_h + 40 + T * 0.45 + table_h + (T * 0.62 + 30 if puzzle.rows == 2 else 30.0) + 20
	var cards_max := tray.position.y - scene_h - 56 - y
	var cards_h := minf(cards_box.get_combined_minimum_size().y, maxf(cards_max, 200.0))
	cards_scroll.position = Vector2(SIDE, y)
	cards_scroll.size = Vector2(W - SIDE * 2, cards_h)
	cards_box.custom_minimum_size.x = W - SIDE * 2

	var board_top := y + cards_h + 16
	var extra := maxf(0.0, tray.position.y - board_top - scene_h)
	var wy := board_top + extra * 0.3
	room.wall_bottom = wy + window_h + 40
	room.lamp_top = board_top - 16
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
	room.lamp_xs.clear()
	for col in puzzle.layout_spec.get("lamps", []):
		room.lamp_xs.append(table_x + sx * (int(col) + 0.5))
	if fire != "":
		var fx := SIDE if fire == "left" else W - SIDE - FIRE_W
		var fh := T * 1.25
		room.fire_rect = Rect2(fx, room.wall_bottom + 24 - fh, FIRE_W, fh)
	else:
		room.fire_rect = Rect2()

	room.tray_rect = tray
	_tray_slots.clear()
	for g in n:
		var r := g / per_row
		var k := g % per_row
		var in_row := mini(per_row, n - r * per_row)
		var slot_w := tray.size.x / in_row
		var base_y := tray.position.y + 34 + T * 0.92 + r * T * 1.04
		_tray_slots.append(Vector2(tray.position.x + slot_w * (k + 0.5), base_y))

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
	# Top of the screen, over the cards: hints highlight seats on the table, so never cover it.
	toast.position = Vector2((size.x - toast.size.x) / 2.0, top_bar.position.y + top_bar.size.y + 8)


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
		var body := Rect2(t.position + Vector2(_T * 0.05, _T * 0.12), Vector2(_T * 0.9, _T * 0.86))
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
		room.hover_seat = _seat_at(t.position + Vector2(_T / 2, _T * 0.92), p)


func _on_release(p: Vector2) -> void:
	var g := _drag
	var t := tokens[g]
	_drag = -1
	room.hover_seat = -1
	t.create_tween().tween_property(t, "scale", Vector2.ONE, 0.12)
	if not _moved:
		_place_tokens(true)
		_on_guest_tapped(g)
		return
	var s := _seat_at(t.position + Vector2(_T / 2, _T * 0.92), p)
	if s >= 0:
		var occ := puzzle.occupancy(pos)
		var other := occ[s]
		if other >= 0 and other != g:
			pos[other] = pos[g]     # swap (goes to the rug if g came from it)
		pos[g] = s
	else:
		pos[g] = -1
	_after_move()


## Nearest stool to the guest's feet or to the finger, whichever is closer.
## The catch zone is generous (about a stool and a half) so a slightly-off drop still lands.
func _seat_at(feet: Vector2, finger: Vector2) -> int:
	var best := -1
	var best_d := _T * 0.85
	for i in room.seat_points.size():
		for q in [feet, finger + Vector2(0, _T * 0.25)]:
			var d: Vector2 = room.seat_points[i] - q
			var dist := Vector2(d.x, d.y * 1.25).length()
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
## Three steps, each about the same next deduction:
##   1 THINK  - where to look and how to reason (no seat shown)
##   2 NUDGE  - the few seats it narrows down to, or the wish that decides it
##   3 REVEAL - that guest is seated for you (also every press after the third)
## Mistakes on the table are handled first, with the same three steps.

func _on_hint() -> void:
	if solved:
		return
	hints_used += 1
	var left := FREE_HINTS - hints_used
	hint_btn.badge = str(left) if left > 0 else "!"
	var tier := mini(hints_used, 3)
	_clear_hint()

	var logic := SeatingLogic.new(puzzle)
	var occ := puzzle.occupancy(pos)
	var broken := -1
	for i in puzzle.rules.size():
		if puzzle.rule_status(puzzle.rules[i], pos, occ) == SeatingPuzzle.Status.BROKEN:
			broken = i
			break
	if broken >= 0 or logic.count_solutions(logic.domains(pos), 1) == 0:
		_hint_mistake(tier, broken)
	else:
		_hint_deduce(tier, logic.explain(pos))


func _gname(g: int) -> String:
	return puzzle.guests[g]["name"]


func _hint_mistake(tier: int, broken: int) -> void:
	# The valid seating that keeps the most of the player's work tells us who is out of place.
	var best := PackedInt32Array()
	var best_match := -1
	for sol in SeatingLogic.new(puzzle).solutions([], 60):
		var m := 0
		for g in pos.size():
			if pos[g] >= 0 and pos[g] == sol[g]:
				m += 1
		if m > best_match:
			best_match = m
			best = sol
	var culprit := -1
	if broken >= 0:
		var owner: int = puzzle.rules[broken]["a"]
		if pos[owner] >= 0 and pos[owner] != best[owner]:
			culprit = owner
	if culprit < 0:
		for g in pos.size():
			if pos[g] >= 0 and pos[g] != best[g]:
				culprit = g
				break
	match tier:
		1:
			if broken >= 0:
				var owner: int = puzzle.rules[broken]["a"]
				_shake(owner)
				_flash_card(owner)
				_show_toast("%s isn't happy. Read their wishes again: who would they rather have nearby?" % _gname(owner), 4.0)
			else:
				_show_toast("Everyone seated looks happy, but there's no room left that works for the guests still waiting. Someone is in the wrong spot.", 4.5)
		2:
			_shake(culprit)
			tokens[culprit].glow = true
			_show_toast("%s is sitting somewhere that can't work out." % _gname(culprit), 4.0)
		_:
			_reveal(culprit, best[culprit], "%s moves to a seat that works." % _gname(culprit))


func _hint_deduce(tier: int, e: Dictionary) -> void:
	if not e.has("guest"):
		_show_toast("Check the red marks: someone's wish isn't met yet.", 3.0)
		return
	var g: int = e["guest"]
	var name := _gname(g)
	var rules: Array = e["rules"]
	var seats: PackedInt32Array = e["seats"]
	match tier:
		1:
			_flash_card(g)
			for i in rules:
				_flash_card(puzzle.rules[i]["a"])
			_show_toast(_think_text(e, g, name, rules), 4.5)
		2:
			tokens[g].glow = true
			_hop(g)
			if seats.size() >= 2 and seats.size() <= 4:
				room.hint_seats = seats
				room.hint_color = puzzle.guests[g]["color"]
				_hint_tween = create_tween().set_loops()
				_hint_tween.tween_property(room, "hint_pulse", 1.0, 0.5).set_trans(Tween.TRANS_SINE)
				_hint_tween.tween_property(room, "hint_pulse", 0.0, 0.5).set_trans(Tween.TRANS_SINE)
				var extra := ""
				if e["kind"] == "what_if":
					extra = " One of them leaves another guest with nowhere to go."
				elif not rules.is_empty():
					extra = " Which wish rules out the others?"
				_show_toast("%s can only be on a glowing seat.%s" % [name, extra], 4.5)
			elif not rules.is_empty():
				var r: Dictionary = puzzle.rules[rules[-1]]
				_flash_card(r["a"])
				_show_toast("The key wish: %s" % puzzle.rule_text(r), 4.5)
			else:
				_show_toast("Count the seats %s could still take. It's fewer than it looks." % name, 4.0)
		_:
			_reveal(g, e["seat"], "%s sits here." % name)


## Tier-1 wording: point at the reasoning, not the seat.
func _think_text(e: Dictionary, g: int, name: String, rules: Array) -> String:
	var r: Dictionary = puzzle.rules[rules[0]] if not rules.is_empty() else {}
	match e["tech"]:
		"direct":
			return "Start with %s. Their wishes leave only a few seats." % name
		"single", "only_seat":
			return "Every guest needs a seat. Look at what's left: is there a spot only %s can take?" % name
		"pair":
			var other: int = r["b"] if r["a"] == g else r["a"]
			return "%s and %s are linked. Where could both of them fit?" % [name, _gname(other)]
		"group":
			match r.get("type", ""):
				"apart_trait", "next_trait", "across_trait":
					var members := puzzle.trait_members(r["trait"], r["a"])
					var who := []
					for m in members:
						who.append(_gname(m))
					return "Who here is %s? (%s) That changes where %s can sit." % [r["trait"], ", ".join(who), name]
				"between", "crowd":
					return "Some wishes need a guest on both sides. End seats can't do that. Where does that leave %s?" % name
				"alone":
					return "Someone wants empty seats beside them. Where is that even possible, and who does it push away?"
			return "Look at the wishes about %s." % name
		"what_if":
			return "Try a \"what if\": imagine %s in each seat they could take. Does everyone else still fit?" % name
		"free":
			return "%s has more than one good seat now. Any choice that keeps everyone happy works!" % name
	return "Look closely at %s." % name


## Seat a guest for the player (sending anyone in that seat back to the rug).
func _reveal(g: int, seat: int, text: String) -> void:
	var occ := puzzle.occupancy(pos)
	if occ[seat] >= 0 and occ[seat] != g:
		pos[occ[seat]] = -1
	pos[g] = seat
	_after_move()
	if not solved:
		_hop(g)
		_show_toast(text, 2.5)


func _clear_hint() -> void:
	if _hint_tween:
		_hint_tween.kill()
		_hint_tween = null
	room.hint_seats = PackedInt32Array()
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
	sb.border_color = (puzzle.guests[g]["color"] as Color).darkened(0.2)
	sb.set_border_width_all(6)
	var card: PanelContainer = card_of[g]
	card.queue_redraw()
	cards_scroll.ensure_control_visible(card)
	get_tree().create_timer(1.6).timeout.connect(func():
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

func _stars() -> int:
	if hints_used == 0:
		return 3
	return 2 if hints_used < FREE_HINTS else 1


func _win() -> void:
	solved = true
	_hide_toast()
	var s := _stars()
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
	# Draw order: guests use z 0-3500 (by depth); confetti, dim layer and panel sit above them.
	var confetti := Confetti.new()
	confetti.z_index = 4092
	add_child(confetti)
	await get_tree().create_timer(1.0).timeout
	_show_win_panel(s)


func _show_win_panel(s: int) -> void:
	var dim := ColorRect.new()
	dim.color = Color(Palette.INK, 0.0)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.z_index = 10   # above the room, below the guests: the happy table stays lit
	add_child(dim)
	dim.create_tween().tween_property(dim, "color:a", 0.35, 0.25)

	var panel := PanelContainer.new()
	var sb := UiTheme.rounded_box(Palette.CARD, 48, 4, Palette.CARD_EDGE)
	sb.content_margin_left = 56
	sb.content_margin_right = 56
	sb.content_margin_top = 44
	sb.content_margin_bottom = 48
	panel.add_theme_stylebox_override("panel", sb)
	panel.z_index = 4095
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
	# Over the (now empty) waiting rug, so the seated guests stay visible above it.
	var lowest := 0.0
	for p in room.seat_points:
		lowest = maxf(lowest, p.y)
	# Below the table if it fits, otherwise over the wish cards (no longer needed once solved).
	var py := lowest + _T * 0.22
	if py + panel.size.y > size.y - 24:
		py = top_bar.position.y + top_bar.size.y + 24
	panel.position = Vector2((size.x - panel.size.x) / 2.0, py)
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


## --hint=N presses the hint button N times (desktop screenshot testing).
func _debug_hints(n: int) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	for i in n:
		_on_hint()
