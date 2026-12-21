extends PuzzleScreen
## Seating puzzle (Dining Room): drag guests onto stools so every wish comes true.

const FIRE_W := 128.0

var puzzle: SeatingPuzzle
var pos := PackedInt32Array()       # seat per guest, -1 = waiting on the rug

var room: RoomView
var token_layer: Control
var tokens: Array[GuestAvatar] = []
var rule_rows: Array = []           # per rule: StatusDot

var _T := 180.0                     # guest token size
var _tray_slots: Array[Vector2] = []
var _drag := -1
var _drag_offset := Vector2.ZERO
var _press_pos := Vector2.ZERO
var _moved := false
var _moods: Array = []
var _hint_tween: Tween


# --- Hooks ---------------------------------------------------------------------

func _setup() -> void:
	puzzle = SeatingPuzzle.from_dict(level)
	pos = puzzle.empty_assignment()


func _build_board() -> void:
	room = RoomView.new()
	room.puzzle = puzzle
	room.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(room)


## One card per guest with wishes (name, trait tags, wishes + reasons);
## guests without wishes share a compact row of chips so their traits stay visible.
func _build_cards() -> void:
	rule_rows.resize(puzzle.rules.size())
	var text_w := get_viewport_rect().size.x - SIDE * 2 - 84 - 40 - 64
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 10)
	chips.add_theme_constant_override("v_separation", 10)
	for g in puzzle.guest_count():
		var mine := []
		for i in puzzle.rules.size():
			if puzzle.rules[i]["a"] == g:
				mine.append(i)
		var id: String = puzzle.guests[g]["id"]
		var col := make_card(g, id, 76.0 if not mine.is_empty() else 60.0, null if not mine.is_empty() else chips)
		col.add_child(name_row(id))
		for i in mine:
			var r: Dictionary = puzzle.rules[i]
			var s := puzzle.rule_text(r, func(gg, n): return name_bb(puzzle.guests[gg]["id"], n), false, trait_bb)
			if r["why"] != "":
				s += " " + soft_bb("(" + r["why"] + ")")
			rule_rows[i] = add_line(col, s, text_w)
	if chips.get_child_count() > 0:
		cards_box.add_child(chips)


func _build_overlay() -> void:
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
	# Now and then a waiting guest fidgets on the rug (cheap: one short tween every few seconds).
	var fidget := Timer.new()
	fidget.wait_time = 5.5   # rare: each hop makes the game draw frames (battery)
	fidget.autostart = true
	fidget.timeout.connect(func():
		var waiting := []
		for g in pos.size():
			if pos[g] < 0 and g != _drag:
				waiting.append(g)
		if not waiting.is_empty() and not solved:
			_hop(waiting[randi() % waiting.size()]))
	add_child(fidget)


func _layout() -> void:
	var W := size.x
	var H := size.y
	if W <= 0 or H <= 0:
		return
	var inset := safe_insets()
	var cols := puzzle.cols
	var fire := str(puzzle.layout_spec.get("fire", ""))
	var n := puzzle.guest_count()
	var tray_rows := 2 if n >= 7 else 1
	var per_row := ceili(float(n) / tray_rows)
	var y := layout_top_bar()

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
	var cards_h := layout_cards(y, tray.position.y - scene_h - 56 - y)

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
	_place_tokens(false)
	room.queue_redraw()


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
				Sfx.play("sad")
			elif m == GuestAvatar.Mood.HAPPY:
				_hop(g)
				Sfx.play("happy", 0.95 + 0.04 * (g % 4))
		_moods[g] = m
		tokens[g].mood = m
	if animate:
		_place_tokens(true)


func _is_solved() -> bool:
	return puzzle.is_solved(pos)


func _on_restart() -> void:
	pos = puzzle.empty_assignment()
	_refresh(false)
	_place_tokens(true)


func _on_card_tapped(key) -> void:
	_hop(key)
	flash_card(key)


func _celebrate() -> void:
	for g in tokens.size():
		var t := tokens[g]
		t.mood = GuestAvatar.Mood.HAPPY
		# Use the seat position, not t.position: the guest may still be sliding into place.
		var base := _token_pos_for(_anchor(g))
		var tw := t.create_tween()
		tw.tween_interval(0.25 + g * 0.07)
		tw.tween_property(t, "position:y", base.y - 46, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(t, "position:y", base.y, 0.22).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


## Below the table if it fits, otherwise over the wish cards (no longer needed once solved).
func _win_panel_y(panel_h: float) -> float:
	var lowest := 0.0
	for p in room.seat_points:
		lowest = maxf(lowest, p.y)
	var py := lowest + _T * 0.22
	if py + panel_h > size.y - 24:
		py = top_bar.position.y + top_bar.size.y + 24
	return py


func _debug_solve() -> void:
	pos = puzzle.solution.duplicate()
	after_change()


func _debug_partial(fraction: float) -> void:
	for g in int(round(pos.size() * fraction)):
		pos[g] = puzzle.solution[g]
	_tip_showing = false
	hide_toast()
	_refresh(false)
	_place_tokens(false)


# --- Tokens --------------------------------------------------------------------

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
	Sfx.play("pick")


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
		_hop(g)
		if card_of.has(g):
			flash_card(g)
		return
	var s := _seat_at(t.position + Vector2(_T / 2, _T * 0.92), p)
	if s >= 0:
		var occ := puzzle.occupancy(pos)
		var other := occ[s]
		if other >= 0 and other != g:
			pos[other] = pos[g]     # swap (goes to the rug if g came from it)
		pos[g] = s
		Sfx.play("drop")
	else:
		pos[g] = -1
		Sfx.play("drop", 0.8)
	after_change()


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


# --- Hints -------------------------------------------------------------------
## Three steps, each about the same next deduction:
##   1 THINK  - where to look and how to reason (no seat shown)
##   2 NUDGE  - the few seats it narrows down to, or the wish that decides it
##   3 REVEAL - that guest is seated for you (also every press after the third)
## Mistakes on the table are handled first, with the same three steps.

func _give_hint(tier: int) -> void:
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
				flash_card(owner)
				show_toast("%s isn't happy. Read their wishes again: who would they rather have nearby?" % _gname(owner), 4.0)
			else:
				show_toast("Everyone seated looks happy, but there's no room left that works for the guests still waiting. Someone is in the wrong spot.", 4.5)
		2:
			_shake(culprit)
			tokens[culprit].glow = true
			show_toast("%s is sitting somewhere that can't work out." % _gname(culprit), 4.0)
		_:
			_reveal(culprit, best[culprit], "%s moves to a seat that works." % _gname(culprit))


func _hint_deduce(tier: int, e: Dictionary) -> void:
	if not e.has("guest"):
		show_toast("Check the red marks: someone's wish isn't met yet.", 3.0)
		return
	var g: int = e["guest"]
	var name := _gname(g)
	var rules: Array = e["rules"]
	var seats: PackedInt32Array = e["seats"]
	match tier:
		1:
			flash_card(g)
			for i in rules:
				flash_card(puzzle.rules[i]["a"])
			show_toast(_think_text(e, g, name, rules), 4.5)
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
				show_toast("%s can only be on a glowing seat.%s" % [name, extra], 4.5)
			elif not rules.is_empty():
				var r: Dictionary = puzzle.rules[e["key"] if e.get("key", -1) >= 0 else rules[-1]]
				flash_card(r["a"])
				show_toast("The key wish: %s" % puzzle.rule_text(r), 4.5)
			else:
				show_toast("Count the seats %s could still take. It's fewer than it looks." % name, 4.0)
		_:
			_reveal(g, e["seat"], "%s sits here." % name)


## Tier-1 wording: point at the reasoning, not the seat.
func _think_text(e: Dictionary, g: int, name: String, rules: Array) -> String:
	# The wish behind the final step, not the first one that narrowed this guest down.
	var key: int = e.get("key", -1)
	if key < 0 and not rules.is_empty():
		key = rules[-1]
	var r: Dictionary = puzzle.rules[key] if key >= 0 else {}
	match e["tech"]:
		"direct":
			return "Start with %s. Their wishes leave only a few seats." % name
		"single", "only_seat":
			return "Every guest needs a seat. Look at what's left: is there a spot only %s can take?" % name
		"pair":
			var other: int = -1
			if int(r.get("b", -1)) >= 0:
				other = r["b"] if r["a"] == g else r["a"]
			if other < 0 or other == g:
				return "Who does %s want close by, or far away? Where could both of them fit?" % name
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
	after_change()
	if not solved:
		_hop(g)
		show_toast(text, 2.5)


func _clear_hint() -> void:
	if _hint_tween:
		_hint_tween.kill()
		_hint_tween = null
	if room:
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


## Messages go on the wall between the wish cards and the windows when there's room,
## so neither the wishes nor the stools (which hints light up) get covered.
func _toast_y(h: float) -> float:
	var top := cards_scroll.position.y + cards_scroll.size.y + 12
	var windows_top := room.wall_bottom - _T * 0.95 - 40
	if windows_top - top >= h:
		return top + (windows_top - top - h) / 2.0
	return top
