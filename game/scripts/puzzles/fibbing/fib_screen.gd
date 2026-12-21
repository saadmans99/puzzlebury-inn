extends PuzzleScreen
## "Who's fibbing?" (the Lobby). Tap a suspect to mark them truthful / fibbing;
## drag the magnifier onto whoever did it. Each statement shows whether it fits your marks.

const NONE := LobbyView.Mark.NONE
const FIB := LobbyView.Mark.FIB
const TRUTH := LobbyView.Mark.TRUTH

var puzzle: FibPuzzle
var marks: Array = []          # per suspect: NONE / FIB / TRUTH
var accused := -1

var lobby: LobbyView
var tokens: Array[GuestAvatar] = []
var magnifier: Magnifier
var lines: Array = []          # per suspect: StatusDot for their statement
var counter: RichTextLabel

var _T := 180.0
var _dragging := false
var _press_pos := Vector2.ZERO
var _press_suspect := -1
var _drag_offset := Vector2.ZERO


# --- Hooks ---------------------------------------------------------------------

func _setup() -> void:
	puzzle = FibPuzzle.from_dict(level)
	for i in puzzle.count():
		marks.append(NONE)


func _win_title() -> String:
	return "Case closed!"


func _build_board() -> void:
	lobby = LobbyView.new()
	lobby.set_anchors_preset(Control.PRESET_FULL_RECT)
	lobby.marks = marks
	lobby.incident = puzzle.incident
	add_child(lobby)


func _build_cards() -> void:
	var w := get_viewport_rect().size.x - SIDE * 2
	# The incident and the rule of this case.
	var col := make_card("case")
	var head := rich_text("[b]%s[/b]" % FibPuzzle.INCIDENTS[puzzle.incident]["text"], w - 60, 36)
	col.add_child(head)
	col.add_child(rich_text(soft_bb(puzzle.rule_text()), w - 60, 30))
	counter = rich_text("", w - 60, 30)
	col.add_child(counter)
	# One card per suspect with their statement.
	var text_w := w - 84 - 40 - 64
	lines.resize(puzzle.count())
	for s in puzzle.statements:
		var i: int = s["by"]
		var id := puzzle.suspects[i]
		var c := make_card(i, id, 76.0)
		c.add_child(name_row(id))
		var said := puzzle.statement_text(s, func(k): return name_bb(puzzle.suspects[k]), trait_bb)
		lines[i] = add_line(c, "“%s”" % said, text_w)


func _build_overlay() -> void:
	for i in puzzle.count():
		var t := GuestAvatar.new()
		t.setup({"id": puzzle.suspects[i]})
		add_child(t)
		tokens.append(t)
	magnifier = Magnifier.new()
	magnifier.z_index = 3600
	add_child(magnifier)
	# Unmarked suspects fidget now and then (one short tween every few seconds).
	var fidget := Timer.new()
	fidget.wait_time = 6.0   # rare: each hop makes the game draw frames (battery)
	fidget.autostart = true
	fidget.timeout.connect(func():
		var idle := []
		for i in marks.size():
			if marks[i] == NONE and i != accused:
				idle.append(i)
		if not idle.is_empty() and not solved:
			_hop(idle[randi() % idle.size()]))
	add_child(fidget)


func _layout() -> void:
	var W := size.x
	var H := size.y
	if W <= 0 or H <= 0:
		return
	var inset := safe_insets()
	var n := puzzle.count()
	var y := layout_top_bar()
	_T = minf((W - SIDE * 2) / n * 0.92, 210.0)
	var T := _T
	lobby.token_size = T

	# Bottom up: magnifier home, the suspects' row, the desk; cards get what is left.
	var home_h := T * 1.0 + 30
	lobby.home_rect = Rect2(W / 2.0 - T * 0.75, H - inset.y - 16 - home_h, T * 1.5, home_h)
	var row_y := lobby.home_rect.position.y - 90 * T / 100.0 - 40
	var desk_h := T * 0.55
	var scene_h := T * 0.95 + desk_h + 200
	var cards_h := layout_cards(y, row_y - scene_h - y - 20)
	var board_top := y + cards_h + 20
	lobby.wall_bottom = maxf(board_top + desk_h + 120, row_y - T * 0.9)
	lobby.desk_rect = Rect2(W * 0.2, lobby.wall_bottom - desk_h + 10, W * 0.6, desk_h)

	lobby.spots.clear()
	var gap := (W - SIDE * 2) / n
	for i in n:
		lobby.spots.append(Vector2(SIDE + gap * (i + 0.5), row_y))
	for i in n:
		var t := tokens[i]
		t.size = Vector2(T, T)
		t.pivot_offset = Vector2(T / 2, T * 0.92)
		t.position = lobby.spots[i] - Vector2(T / 2, T * 0.92)
		t.z_index = 100
	magnifier.size = Vector2(T * 0.9, T * 0.9)
	if not _dragging:
		_place_magnifier(false)
	lobby.queue_redraw()


func _refresh(animate: bool) -> void:
	var honest := _honest()
	for s in puzzle.statements:
		var i: int = s["by"]
		var t := puzzle.truth(s, accused, honest)
		if honest[i] < 0 or t < 0:
			lines[i].status = StatusDot.PENDING
		else:
			lines[i].status = StatusDot.OK if t == honest[i] else StatusDot.BROKEN
	var fibs := marks.count(FIB)
	var goal := "?" if puzzle.liars < 0 else str(puzzle.liars)
	var color := Palette.BAD if puzzle.liars >= 0 and fibs > puzzle.liars else Palette.INK
	counter.text = "Marked fibbing: [b][color=#%s]%d[/color][/b] of %s" % [color.to_html(false), fibs, goal]
	for i in puzzle.count():
		var m := GuestAvatar.Mood.NEUTRAL
		if marks[i] == TRUTH:
			m = GuestAvatar.Mood.HAPPY
		elif marks[i] == FIB:
			m = GuestAvatar.Mood.SAD
		if animate and m != tokens[i].mood:
			_hop(i)
		tokens[i].mood = m
	lobby.marks = marks
	lobby.queue_redraw()


func _is_solved() -> bool:
	if accused < 0 or marks.has(NONE):
		return false
	return not puzzle.solutions().filter(func(s): return s["culprit"] == accused and s["mask"] == _mask()).is_empty()


func _on_restart() -> void:
	for i in marks.size():
		marks[i] = NONE
	accused = -1
	_place_magnifier(true)
	_refresh(false)


func _on_card_tapped(key) -> void:
	flash_card(key)
	if key is int:
		_hop(key)


func _celebrate() -> void:
	for i in tokens.size():
		var t := tokens[i]
		if i == accused:
			t.mood = GuestAvatar.Mood.SAD
			_shake(i)
			continue
		t.mood = GuestAvatar.Mood.HAPPY
		var base := t.position
		var tw := t.create_tween()
		tw.tween_interval(0.25 + i * 0.07)
		tw.tween_property(t, "position:y", base.y - 40, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(t, "position:y", base.y, 0.22).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


## Messages go on the open wall between the statements and the desk, so neither is covered.
func _toast_y(h: float) -> float:
	var top := cards_scroll.position.y + cards_scroll.size.y + 16
	var bottom := lobby.desk_rect.position.y - 16
	return maxf(top, (top + bottom - h) / 2.0)


func _win_panel_y(panel_h: float) -> float:
	return top_bar.position.y + top_bar.size.y + 24


func _debug_partial(fraction: float) -> void:
	for i in int(round(marks.size() * fraction)):
		marks[i] = FIB if puzzle.solution["liars"].has(i) else TRUTH
	_tip_showing = false
	hide_toast()
	_refresh(false)


func _debug_solve() -> void:
	accused = puzzle.solution["culprit"]
	for i in marks.size():
		marks[i] = FIB if puzzle.solution["liars"].has(i) else TRUTH
	_place_magnifier(true)
	after_change()


# --- State helpers ---------------------------------------------------------------

func _honest() -> Array:
	var h := []
	for m in marks:
		h.append(-1 if m == NONE else (1 if m == TRUTH else 0))
	return h


func _mask() -> int:
	var m := 0
	for i in marks.size():
		if marks[i] == FIB:
			m |= 1 << i
	return m


func _home_pos() -> Vector2:
	return lobby.home_rect.get_center() - magnifier.size * Vector2(0.42, 0.4)


func _place_magnifier(animated: bool) -> void:
	var target := _home_pos()
	if accused >= 0:
		target = lobby.spots[accused] - Vector2(_T * 0.42, _T * 1.62)   # hovering over their head
	if animated:
		magnifier.create_tween().tween_property(magnifier, "position", target, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		magnifier.position = target


func _suspect_at(p: Vector2) -> int:
	for i in tokens.size():
		var t := tokens[i]
		if Rect2(t.position + Vector2(_T * 0.05, _T * 0.1), Vector2(_T * 0.9, _T * 0.9 + 60)).has_point(p):
			return i
	return -1


# --- Input -------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if solved:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press_pos = event.position
			if Rect2(magnifier.position, magnifier.size).has_point(event.position):
				_dragging = true
				_drag_offset = magnifier.position - event.position
				magnifier.create_tween().tween_property(magnifier, "scale", Vector2(1.12, 1.12), 0.1)
				Game.buzz(8)
				Sfx.play("pick")
			else:
				_press_suspect = _suspect_at(event.position)
		else:
			if _dragging:
				_drop_magnifier(event.position)
			elif _press_suspect >= 0 and _suspect_at(event.position) == _press_suspect and event.position.distance_to(_press_pos) < 30:
				_cycle_mark(_press_suspect)
			_press_suspect = -1
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		magnifier.position = event.position + _drag_offset
		lobby.highlight = _suspect_at(magnifier.position + magnifier.size * 0.42)
		accept_event()


func _drop_magnifier(p: Vector2) -> void:
	_dragging = false
	lobby.highlight = -1
	magnifier.create_tween().tween_property(magnifier, "scale", Vector2.ONE, 0.12)
	var target := _suspect_at(magnifier.position + magnifier.size * 0.42)
	if target < 0:
		target = _suspect_at(p)
	accused = target
	Sfx.play("drop", 1.0 if target >= 0 else 0.8)
	_place_magnifier(true)
	after_change()
	if not solved and accused >= 0 and marks.has(NONE):
		show_toast("Now mark everyone as truthful or fibbing. The case closes when it all fits.", 3.5)
	else:
		_explain_unfinished()


func _cycle_mark(i: int) -> void:
	marks[i] = {NONE: TRUTH, TRUTH: FIB, FIB: NONE}[marks[i]]
	Sfx.play("tap", {NONE: 1.0, TRUTH: 1.25, FIB: 0.8}[marks[i]])
	after_change()
	_explain_unfinished()


## Everyone is marked but the case didn't close: say what doesn't fit (without solving it).
func _explain_unfinished() -> void:
	if solved or marks.has(NONE):
		return
	if accused < 0:
		show_toast("Everyone's marked. Now drag the magnifier onto whoever did it!", 3.5)
		return
	var fibs := marks.count(FIB)
	if puzzle.liars >= 0 and fibs != puzzle.liars:
		show_toast("Exactly %d %s fibbing, but you've marked %d." % [puzzle.liars, "is" if puzzle.liars == 1 else "are", fibs], 3.5)
	elif puzzle.culprit_lies and marks[accused] == TRUTH:
		show_toast("The culprit is one of the fibbers.", 3.0)
	elif lines.any(func(d): return d.status == StatusDot.BROKEN):
		show_toast("The red statements don't fit your marks.", 3.0)
	else:
		show_toast("Something doesn't add up yet. Check who you've accused.", 3.0)


# --- Hints -------------------------------------------------------------------
## 1 THINK: how to approach it. 2 NUDGE: rule one suspect out (with the reason) or point at a
## statement that settles someone. 3 REVEAL: accuse the culprit / mark one suspect for you.

func _give_hint(tier: int) -> void:
	var sol_c: int = puzzle.solution["culprit"]
	var sol_fib: Array = puzzle.solution["liars"]
	# Mistakes first.
	var wrong := -1
	var wrong_is_accuse := false
	if accused >= 0 and accused != sol_c:
		wrong = accused
		wrong_is_accuse = true
	else:
		for i in marks.size():
			if marks[i] != NONE and (marks[i] == FIB) != sol_fib.has(i):
				wrong = i
				break
	if wrong >= 0:
		var name := Cast.display_name(puzzle.suspects[wrong])
		match tier:
			1:
				flash_card(wrong)
				show_toast("Something you've decided doesn't add up. Take another look at %s." % name, 4.0)
			2:
				_shake(wrong)
				tokens[wrong].glow = true
				if wrong_is_accuse:
					show_toast("%s didn't do it." % name, 3.5)
				else:
					show_toast("%s isn't %s." % [name, "fibbing" if marks[wrong] == FIB else "telling the truth"], 3.5)
			_:
				if wrong_is_accuse:
					accused = sol_c
					_place_magnifier(true)
				else:
					marks[wrong] = FIB if sol_fib.has(wrong) else TRUTH
				after_change()
				show_toast("Fixed: %s." % name, 2.5)
		return

	if accused < 0:
		match tier:
			1:
				var how := "Pick a suspect, pretend they did it, and see who would be fibbing."
				if puzzle.liars >= 0:
					how += " Does that make exactly %d?" % puzzle.liars
				else:
					how = "Look for two statements that can't both be true: one of those two is fibbing."
				show_toast(how, 5.0)
			2:
				var x := _easiest_wrong_suspect()
				var r := puzzle.reason(x)
				var name := Cast.display_name(puzzle.suspects[x])
				var why := "the statements wouldn't add up."
				match r["why"]:
					"count":
						why = "the number of fibbers wouldn't match." if puzzle.liars >= 0 else "someone would have to be honest and fibbing at once."
					"conflict":
						why = "%s would have to be both truthful and fibbing." % Cast.display_name(puzzle.suspects[r["who"]])
					"culprit_honest":
						why = "they'd be telling the truth, but the culprit fibs."
				tokens[x].glow = true
				_shake(x)
				show_toast("Try it: if %s did it, %s So it wasn't %s." % [name, why, name], 5.0)
			_:
				accused = sol_c
				_place_magnifier(true)
				after_change()
				show_toast("It was %s!" % Cast.display_name(puzzle.suspects[sol_c]), 2.5)
		return

	# Culprit found; help with the marks.
	var next := -1
	for i in marks.size():
		if marks[i] == NONE:
			var s: Dictionary = puzzle.statements[i]
			if s["type"] in FibPuzzle.CULPRIT_ONLY:
				next = i
				break
			if next < 0:
				next = i
	if next < 0:
		show_toast("Check the red marks: a statement doesn't fit.", 3.0)
		return
	var nm := Cast.display_name(puzzle.suspects[next])
	match tier:
		1:
			show_toast("You know who did it. Now go through the statements: is each one true or false?", 4.5)
		2:
			flash_card(next)
			tokens[next].glow = true
			show_toast("Look at what %s said. Is it true, now that you know who did it?" % nm, 4.5)
		_:
			marks[next] = FIB if sol_fib.has(next) else TRUTH
			after_change()
			show_toast("%s is %s." % [nm, "fibbing" if marks[next] == FIB else "telling the truth"], 2.5)


## The wrong suspect that is quickest to rule out by reasoning.
func _easiest_wrong_suspect() -> int:
	var best := -1
	var best_steps := 1 << 30
	for c in puzzle.count():
		if c == puzzle.solution["culprit"]:
			continue
		var r := puzzle.reason(c)
		var cost: int = r["steps"] + 10 * r["splits"]
		if cost < best_steps:
			best = c
			best_steps = cost
	return best


func _clear_hint() -> void:
	for t in tokens:
		t.glow = false
	if lobby:
		lobby.highlight = -1


# --- Feedback ----------------------------------------------------------------

func _hop(i: int) -> void:
	var t := tokens[i]
	var tw := t.create_tween()
	tw.tween_property(t, "scale", Vector2(0.92, 1.1), 0.09)
	tw.tween_property(t, "scale", Vector2(1.06, 0.95), 0.09)
	tw.tween_property(t, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _shake(i: int) -> void:
	var t := tokens[i]
	var tw := t.create_tween()
	for a in [0.12, -0.12, 0.08, -0.06, 0.0]:
		tw.tween_property(t, "rotation", a, 0.06)
