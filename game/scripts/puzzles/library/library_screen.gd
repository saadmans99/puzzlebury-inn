extends PuzzleScreen
## The Library: "what comes next?" patterns (numbers / shapes, multiple choice) and
## riddles (spell the answer with letter tiles). Wrong answers cost a star, like a hint.


## A tile showing a number, a symbol, a letter, or "?".
class Tile:
	extends Control
	signal tapped(tile)
	var value: Variant = null       # int, Dictionary (symbol) or String (letter)
	var blank := false
	var crossed := false:
		set(v):
			crossed = v
			queue_redraw()
	var accent := false:
		set(v):
			accent = v
			queue_redraw()

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			tapped.emit(self)
			accept_event()

	func _draw() -> void:
		if size.x < 10:
			return
		var r := Rect2(Vector2(3, 3), size - Vector2(6, 6))
		var fill := Palette.CARD if not crossed else Palette.PENDING.lightened(0.3)
		var edge := Palette.ACCENT if accent else (Palette.CARD_EDGE if not blank else Palette.ACCENT)
		DrawUtil.shape(self, DrawUtil.rounded_rect(r, r.size.x * 0.18), fill, edge, 5.0 if (accent or blank) else 3.0)
		var font: Font = UiTheme.title_font
		if blank and value == null:
			_text(font, "?", Palette.ACCENT)
		elif value is Dictionary:
			LibraryView.draw_symbol(self, r.grow(-6), value)
		elif value != null:
			_text(font, str(value), Palette.INK if not crossed else Color(Palette.INK_SOFT, 0.5))
		if crossed:
			draw_line(r.position + Vector2(12, r.size.y - 12), r.end - Vector2(12, r.size.y - 12), Palette.BAD, 5.0, true)

	func _text(font: Font, s: String, col: Color) -> void:
		var fs := int(minf(size.y * 0.5, size.x * 1.6 / maxf(1, s.length())))
		var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2((size.x - w) / 2.0, size.y / 2.0 + fs * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


var kind := "numbers"
var pattern: PatternPuzzle
var view: LibraryView
var seq_tiles: Array[Tile] = []
var option_tiles: Array[Tile] = []
var slots: Array[Tile] = []
var letter_tiles: Array[Tile] = []
var answer := ""
var _slot_src := []          # per slot: index of the letter tile placed there, or -1


# --- Hooks ---------------------------------------------------------------------

func _setup() -> void:
	kind = str(level["kind"])
	if kind != "riddle":
		pattern = PatternPuzzle.from_dict(level)
	else:
		answer = str(level["a"])


func _win_title() -> String:
	return "Well spotted!" if kind != "riddle" else "Riddle solved!"


func _build_board() -> void:
	view = LibraryView.new()
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(view)


func _build_cards() -> void:
	var w := get_viewport_rect().size.x - SIDE * 2
	var col := make_card("q", "hunch" if kind == "riddle" else "granny", 76.0)
	if kind == "riddle":
		col.add_child(rich_text("[b]Riddle[/b]", w - 140, 30))
		col.add_child(rich_text(str(level["q"]), w - 140, 34))
	else:
		var gap := "What comes next?" if pattern.blank == pattern.terms.size() - 1 else "What fills the gap?"
		col.add_child(rich_text("[b]%s[/b]" % gap, w - 140, 36))
		col.add_child(rich_text(soft_bb("Find the rule, then pick the right tile."), w - 140, 30))


func _build_overlay() -> void:
	if kind == "riddle":
		for i in answer.length():
			var s := Tile.new()
			s.blank = true
			s.tapped.connect(_on_slot.bind(i))
			add_child(s)
			slots.append(s)
			_slot_src.append(-1)
		var letters: Array = level["letters"]
		for i in letters.size():
			var t := Tile.new()
			t.value = str(letters[i])
			t.tapped.connect(_on_letter.bind(i))
			add_child(t)
			letter_tiles.append(t)
	else:
		for i in pattern.terms.size():
			var t := Tile.new()
			t.value = null if i == pattern.blank else pattern.terms[i]
			t.blank = i == pattern.blank
			add_child(t)
			seq_tiles.append(t)
		for i in pattern.options.size():
			var o := Tile.new()
			o.value = pattern.options[i]
			o.tapped.connect(_on_option.bind(i))
			add_child(o)
			option_tiles.append(o)


func _layout() -> void:
	var W := size.x
	var H := size.y
	if W <= 0 or H <= 0:
		return
	var inset := safe_insets()
	var y := layout_top_bar()
	var cards_h := layout_cards(y, 420)
	var top := y + cards_h + 30
	view.shelf_top = top
	if kind == "riddle":
		var n := slots.size()
		var sw := minf((W - SIDE * 2) / n - 8, 120.0)
		var sx := (W - n * (sw + 8)) / 2.0
		var sy := top + 60
		for i in n:
			slots[i].position = Vector2(sx + i * (sw + 8), sy)
			slots[i].size = Vector2(sw, sw * 1.15)
		view.shelf_bottom = sy + sw * 1.15 + 60
		var m := letter_tiles.size()
		var per := ceili(m / 2.0)
		var lw := minf((W - SIDE * 2) / per - 12, 150.0)
		for i in m:
			var r := i / per
			var k := i % per
			var in_row := mini(per, m - r * per)
			var rx := (W - in_row * (lw + 12)) / 2.0
			letter_tiles[i].position = Vector2(rx + k * (lw + 12), view.shelf_bottom + 170 + r * (lw + 20))
			letter_tiles[i].size = Vector2(lw, lw)
	else:
		var n := seq_tiles.size()
		var tw := minf((W - SIDE * 2) / n - 8, 150.0)
		var sx := (W - n * (tw + 8)) / 2.0
		var sy := top + 70
		for i in n:
			seq_tiles[i].position = Vector2(sx + i * (tw + 8), sy)
			seq_tiles[i].size = Vector2(tw, tw * 1.1)
		view.shelf_bottom = sy + tw * 1.1 + 70
		var ow := minf((W - SIDE * 2 - 40) / 2.0, 360.0)
		# Below the space where hint messages appear; the tiles fill the rest of the screen.
		var oh := minf(ow * 0.8, (H - inset.y - view.shelf_bottom - 230) / 2.0)
		for i in option_tiles.size():
			var ox := W / 2.0 - ow - 20 + (i % 2) * (ow + 40)
			var oy := view.shelf_bottom + 170 + (i / 2) * (oh + 30)
			option_tiles[i].position = Vector2(ox, oy)
			option_tiles[i].size = Vector2(ow, oh)
	view.queue_redraw()


func _toast_y(_h: float) -> float:
	return view.shelf_bottom + 6


func _on_restart() -> void:
	if kind == "riddle":
		for i in slots.size():
			_take_back(i)


func _on_card_tapped(key) -> void:
	flash_card(key)


func _celebrate() -> void:
	var tiles: Array = slots if kind == "riddle" else [seq_tiles[pattern.blank]]
	for i in tiles.size():
		var t: Tile = tiles[i]
		t.accent = true
		t.pivot_offset = t.size / 2.0
		var tw := t.create_tween()
		tw.tween_interval(i * 0.06)
		tw.tween_property(t, "scale", Vector2(1.15, 1.15), 0.12)
		tw.tween_property(t, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _debug_partial(fraction: float) -> void:
	_tip_showing = false
	hide_toast()
	if kind == "riddle":
		for i in int(round(answer.length() * fraction)):
			for k in letter_tiles.size():
				if letter_tiles[k].visible and letter_tiles[k].value == answer[i]:
					_on_letter(letter_tiles[k], k)
					break


func _debug_solve() -> void:
	if kind == "riddle":
		for i in answer.length():
			for k in letter_tiles.size():
				if letter_tiles[k].visible and letter_tiles[k].value == answer[i]:
					_on_letter(letter_tiles[k], k)
					break
	else:
		_on_option(option_tiles[pattern.answer], pattern.answer)


# --- Patterns ------------------------------------------------------------------------

func _on_option(_t, i: int) -> void:
	if solved or option_tiles[i].crossed:
		return
	if _tip_showing:
		_tip_showing = false
		hide_toast()
	if i == pattern.answer:
		seq_tiles[pattern.blank].value = pattern.options[i]
		seq_tiles[pattern.blank].queue_redraw()
		_win()
	else:
		_wrong(option_tiles[i])
		option_tiles[i].crossed = true


## A wrong answer costs a star, the same as a hint.
func _wrong(t: Control) -> void:
	hints_used += 1
	var left := FREE_HINTS - hints_used
	hint_btn.badge = str(left) if left > 0 else "!"
	Game.buzz(30)
	Sfx.play("wrong")
	t.pivot_offset = t.size / 2.0
	var tw := t.create_tween()
	for a in [0.06, -0.06, 0.04, -0.03, 0.0]:
		tw.tween_property(t, "rotation", a, 0.05)
	show_toast("Not that one. Wrong guesses cost a star, like hints.", 2.5)


# --- Riddles -------------------------------------------------------------------------

func _on_letter(_t, k: int) -> void:
	if solved or not letter_tiles[k].visible:
		return
	if _tip_showing:
		_tip_showing = false
		hide_toast()
	var slot := _slot_src.find(-1)
	if slot < 0:
		return
	_slot_src[slot] = k
	slots[slot].value = letter_tiles[k].value
	slots[slot].queue_redraw()
	letter_tiles[k].visible = false
	Game.buzz(6)
	Sfx.play("letter", 0.9 + 0.05 * slot)
	if not _slot_src.has(-1):
		_check_word()


func _on_slot(_t, i: int) -> void:
	if not solved:
		_take_back(i)


func _take_back(i: int) -> void:
	var k: int = _slot_src[i]
	if k < 0 or slots[i].accent:
		return   # empty, or revealed by a hint
	letter_tiles[k].visible = true
	_slot_src[i] = -1
	Sfx.play("tap", 0.8)
	slots[i].value = null
	slots[i].queue_redraw()


func _word() -> String:
	var s := ""
	for t in slots:
		s += str(t.value) if t.value != null else "_"
	return s


func _check_word() -> void:
	if _word() == answer:
		_win()
		return
	for i in slots.size():
		_wrong_flash(slots[i])
	_wrong(slots[0])


func _wrong_flash(t: Tile) -> void:
	t.crossed = true
	get_tree().create_timer(0.6).timeout.connect(func():
		if is_instance_valid(t):
			t.crossed = false)


# --- Hints -------------------------------------------------------------------
## Patterns: 1 where to look, 2 the rule in words + one wrong tile crossed, 3 answer.
## Riddles: 1 a nudge, 2 first letter placed + decoys removed, 3 the whole word.

func _give_hint(tier: int) -> void:
	if kind == "riddle":
		match tier:
			1:
				flash_card("q")
				show_toast(str(level["nudge"]), 4.0)
			2:
				_clear_riddle_decoys()
				_reveal_letter(0)
				show_toast("It starts with %s. The extra letters are gone." % answer[0], 3.5)
			_:
				for i in answer.length():
					_reveal_letter(i)
				if _word() == answer:
					_win()
		return
	match tier:
		1:
			var how := "Look at the jumps between neighbouring numbers. Do the jumps follow a pattern too?"
			match pattern.family:
				"multiply": how = "Adding doesn't work here. Try another way to get from one number to the next."
				"fib": how = "Look at three numbers in a row. How is the third one made?"
				"alternate": how = "Look at every other number."
				"squares": how = "These numbers might be familiar from times tables: 4, 9, 16..."
			if kind == "shapes":
				how = "Look at one thing at a time: the shape, the color, the turn, the dots."
			show_toast(how, 4.5)
		2:
			for i in option_tiles.size():
				if i != pattern.answer and not option_tiles[i].crossed:
					option_tiles[i].crossed = true
					break
			show_toast(pattern.explain, 5.0)
		_:
			_on_option(option_tiles[pattern.answer], pattern.answer)


func _clear_riddle_decoys() -> void:
	var needed := {}
	for ch in answer:
		needed[ch] = needed.get(ch, 0) + 1
	for i in _slot_src.size():
		if _slot_src[i] >= 0:
			var ch: String = letter_tiles[_slot_src[i]].value
			needed[ch] = needed.get(ch, 0) - 1
	for t in letter_tiles:
		if not t.visible:
			continue
		var ch: String = t.value
		if needed.get(ch, 0) > 0:
			needed[ch] -= 1
		else:
			t.visible = false


## Put the right letter in slot i (taking back whatever was there) and pin it.
func _reveal_letter(i: int) -> void:
	_take_back(i)
	for k in letter_tiles.size():
		if letter_tiles[k].visible and letter_tiles[k].value == answer[i]:
			_slot_src[i] = k
			slots[i].value = answer[i]
			slots[i].accent = true
			letter_tiles[k].visible = false
			return
	# The letter sits in another slot: swap it over.
	for j in slots.size():
		if j != i and slots[j].value == answer[i] and not slots[j].accent:
			_slot_src[i] = _slot_src[j]
			slots[i].value = answer[i]
			slots[i].accent = true
			_slot_src[j] = -1
			slots[j].value = null
			slots[j].queue_redraw()
			return
