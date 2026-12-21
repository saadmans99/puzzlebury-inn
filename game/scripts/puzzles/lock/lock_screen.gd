extends PuzzleScreen
## "Crack the code" (the Safe). Roll the dials, press Try; every clue shows whether
## the tried code fits it. The notepad lets the player cross out / circle digits.


## The guessed digits of a code-breaking clue, drawn as little tiles.
class DigitTiles:
	extends Control
	var digits := PackedInt32Array()

	func _init(d: PackedInt32Array) -> void:
		digits = d
		custom_minimum_size = Vector2(d.size() * 50 + 6, 54)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var font: Font = UiTheme.title_font
		for i in digits.size():
			var r := Rect2(i * 50 + 2, 4, 44, 46)
			DrawUtil.shape(self, DrawUtil.rounded_rect(r, 10), Color("#fff3d6"), Color("#c9a24a"), 2.5)
			var s := str(digits[i])
			var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
			draw_string(font, Vector2(r.get_center().x - w / 2.0, r.get_center().y + 12), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Palette.INK)


var puzzle: LockPuzzle
var view: LockView
var dials: Array[Dial] = []
var notepad: NotePad
var try_btn: Button
var clue_dots: Array = []
var _shake_tween: Tween
var _revealed := 0
var _pad_label: Label


# --- Hooks ---------------------------------------------------------------------

func _setup() -> void:
	puzzle = LockPuzzle.from_dict(level)


func _win_title() -> String:
	return "Unlocked!"


func _build_board() -> void:
	view = LockView.new()
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(view)


func _build_cards() -> void:
	var w := get_viewport_rect().size.x - SIDE * 2
	var col := make_card("title", puzzle.owner, 76.0)
	col.add_child(rich_text("[b]%s[/b]" % puzzle.title(), w - 140, 34))
	col.add_child(rich_text(soft_bb("%d digits, all different." % puzzle.digits), w - 140, 28))
	var clues_col := make_card("clues")
	for i in puzzle.clues.size():
		var c: Dictionary = puzzle.clues[i]
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		clues_col.add_child(line)
		var dot := StatusDot.new()
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(dot)
		clue_dots.append(dot)
		var text_w := w - 90
		if c["type"] == "guess":
			var tiles := DigitTiles.new(c["g"])
			tiles.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.add_child(tiles)
			text_w -= tiles.custom_minimum_size.x + 10
		var t := rich_text(puzzle.clue_text(c), text_w, 30)
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(t)


func _build_overlay() -> void:
	for i in puzzle.digits:
		var d := Dial.new()
		d.changed.connect(_on_dial_changed)
		add_child(d)
		dials.append(d)
	notepad = NotePad.new()
	add_child(notepad)
	_pad_label = Label.new()
	_pad_label.text = "Your notes: tap a digit to cross it out or circle it"
	_pad_label.add_theme_font_size_override("font_size", 28)
	_pad_label.add_theme_color_override("font_color", Palette.INK_SOFT)
	_pad_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pad_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pad_label)
	try_btn = Button.new()
	try_btn.text = "Try"
	try_btn.focus_mode = Control.FOCUS_NONE
	try_btn.pressed.connect(_on_try)
	add_child(try_btn)


func _layout() -> void:
	var W := size.x
	var H := size.y
	if W <= 0 or H <= 0:
		return
	var inset := safe_insets()
	var y := layout_top_bar()
	# Bottom up: Try button, notepad, lock (with shackle room); cards get the rest.
	var btn := Rect2(W / 2.0 - 220, H - inset.y - 20 - 130, 440, 130)
	try_btn.position = btn.position
	try_btn.size = btn.size
	var pad_h := minf((W - SIDE * 2) / 10.0, 100.0)
	notepad.position = Vector2(SIDE, btn.position.y - 30 - pad_h)
	notepad.size = Vector2(W - SIDE * 2, pad_h)
	_pad_label.position = Vector2(SIDE, notepad.position.y - 46)
	_pad_label.size = Vector2(W - SIDE * 2, 40)
	var dial_w := minf(180.0, (W - 200) / puzzle.digits - 20)
	var body := Rect2()
	body.size = Vector2(puzzle.digits * (dial_w + 24) + 90, dial_w * 1.45 + 80)
	body.position = Vector2((W - body.size.x) / 2.0, notepad.position.y - 50 - body.size.y)
	var shackle_room := body.size.y * 0.75
	var cards_h := layout_cards(y, body.position.y - shackle_room - y - 20)
	# Centre the lock in the space left between the cards and the notepad.
	var free_top := y + cards_h + 20 + shackle_room
	var slack := maxf(0.0, body.position.y - free_top)
	body.position.y -= slack * 0.3
	view.body_rect = body
	for i in dials.size():
		var d := dials[i]
		d.size = Vector2(dial_w, dial_w * 1.45)
		d.position = Vector2(body.position.x + 45 + i * (dial_w + 24) + 12, body.position.y + 40)
	view.queue_redraw()


func _is_solved() -> bool:
	return false   # only a Try can open the lock


func _on_restart() -> void:
	for d in dials:
		if not d.locked:
			d.value = 0
	for dot in clue_dots:
		dot.status = StatusDot.PENDING


func _on_card_tapped(key) -> void:
	flash_card(key)


func _celebrate() -> void:
	Sfx.play("unlock")
	var tw := view.create_tween()
	tw.tween_property(view, "shackle_lift", 1.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _win_panel_y(panel_h: float) -> float:
	return top_bar.position.y + top_bar.size.y + 24


## A near miss: the right code with the last dial off by one, tried, so the clues light up.
func _debug_partial(_fraction: float) -> void:
	for i in dials.size():
		dials[i].value = puzzle.solution[i]
	dials[-1].value = puzzle.solution[-1] + 1
	_on_try()
	hide_toast()


func _debug_solve() -> void:
	for i in dials.size():
		dials[i].value = puzzle.solution[i]
	_on_try()


# --- Playing ---------------------------------------------------------------------

func _code() -> PackedInt32Array:
	var c := PackedInt32Array()
	for d in dials:
		c.append(d.value)
	return c


func _on_dial_changed() -> void:
	# Results belong to the code that was tried; once the dials move they go grey again.
	for dot in clue_dots:
		dot.status = StatusDot.PENDING
	if _tip_showing:
		_tip_showing = false
		hide_toast()


func _on_try() -> void:
	if solved:
		return
	var code := _code()
	var seen := {}
	for v in code:
		if seen.has(v):
			show_toast("Every digit in this code is different. Try again!", 2.5)
			_shake_lock()
			return
		seen[v] = true
	var all_ok := true
	for i in puzzle.clues.size():
		var ok := LockPuzzle.check(puzzle.clues[i], code)
		clue_dots[i].status = StatusDot.OK if ok else StatusDot.BROKEN
		all_ok = all_ok and ok
	if all_ok:
		_clear_hint()
		_win()
	else:
		_shake_lock()
		show_toast("Not quite. The red clues don't fit that code.", 2.5)


func _shake_lock() -> void:
	Game.buzz(30)
	Sfx.play("wrong")
	if _shake_tween:
		_shake_tween.kill()
	view.shake = 1.0
	_shake_tween = view.create_tween()
	_shake_tween.tween_property(view, "shake", 0.0, 0.4)


# --- Hints -------------------------------------------------------------------
## 1 THINK: which clue to start from and how. 2 NUDGE: fill the notepad with which digits are
## (circled) and aren't (crossed) in the code. 3 REVEAL: set one dial for you (more presses, more dials).

func _give_hint(tier: int) -> void:
	match tier:
		1:
			var nothing := -1
			for i in puzzle.clues.size():
				var c: Dictionary = puzzle.clues[i]
				if c["type"] == "guess" and c["right"] == 0 and c["close"] == 0:
					nothing = i
			flash_card("clues")
			if nothing >= 0:
				show_toast("Start with the clue where nothing is right: none of those digits are in the code. Cross them out on the notepad!", 5.0)
			else:
				show_toast("Find two clues that share a digit. If a digit is in one clue's right place, what does the other clue say about it?", 5.0)
		2:
			# Only what single clues say outright, plus a pointer to the clue to read next.
			var facts := puzzle.direct_facts()
			for d in facts["never"]:
				notepad.set_note(d, NotePad.CROSSED)
			for d in facts["always"]:
				notepad.set_note(d, NotePad.CIRCLED)
			var known := ""
			if not facts["never"].is_empty():
				known = "Crossed-out digits can't be in the code"
				if not facts["always"].is_empty():
					known += "; circled ones must be"
				known += ". "
			elif not facts["always"].is_empty():
				known = "Circled digits must be in the code. "
			var nxt := puzzle.next_clue(facts["never"], facts["always"])
			var shared := puzzle.shared_clues(facts["never"])
			var num := puzzle.number_clue()
			flash_card("clues")
			if nxt >= 0:
				show_toast(known + "Now read the clue %s again: what's left of it?" % _digits_text(puzzle.clues[nxt]["g"]), 5.5)
			elif not shared.is_empty():
				var common: Array = shared[2]
				show_toast(known + "The clues %s and %s share %s. If %s were in the code, where could it go?" % [
					_digits_text(puzzle.clues[shared[0]]["g"]), _digits_text(puzzle.clues[shared[1]]["g"]),
					_and_list(common), str(common[0])], 6.0)
			elif num >= 0:
				show_toast(known + "Now use this clue with what you know: \"%s\"" % puzzle.clue_text(puzzle.clues[num]), 5.5)
			else:
				show_toast(known + "Pick a clue and ask: which digit could be the right one here?", 5.0)
		_:
			for i in dials.size():
				if not dials[i].locked:
					dials[i].value = puzzle.solution[i]
					dials[i].locked = true
					_on_dial_changed()
					show_toast("The %s digit is %d." % [puzzle._pos(i), puzzle.solution[i]], 2.5)
					return
			show_toast("All dials are set. Press Try!", 2.5)


## "6 2 1 3" (a guess as the player sees it on the tiles).
static func _digits_text(g: PackedInt32Array) -> String:
	return " ".join(Array(g).map(func(v): return str(v)))


## "4", "4 and 9", "4, 9 and 1".
static func _and_list(items: Array) -> String:
	var s := items.map(func(v): return str(v))
	if s.size() == 1:
		return s[0]
	return ", ".join(s.slice(0, s.size() - 1)) + " and " + s[-1]


## Messages go just under the clue cards (hints talk about the clues, so never cover them).
func _toast_y(_h: float) -> float:
	return cards_scroll.position.y + cards_scroll.size.y + 12
