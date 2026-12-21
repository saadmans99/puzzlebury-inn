class_name PuzzleScreen
extends Control
## Shared shell for every puzzle type: top bar (back, title, restart, hint with badge),
## a scrolling list of cards, toast messages, hint counting, stars and the win sequence.
## Subclasses override the hooks in the "Hooks" section; everything else is common,
## so a change here (feedback on hints, cards, win screen...) applies to all puzzle types.

const SIDE := 30.0
const FREE_HINTS := 3

var level := {}            # this level's data (Game.level_data())
var hints_used := 0        # star cost: hint presses plus wrong guesses (Library)
var hint_presses := 0      # picks the hint step; wrong guesses must not skip ahead to the answer
var solved := false

var top_bar: HBoxContainer
var title_label: Label
var hint_btn: IconButton
var cards_scroll: DragScroll
var cards_box: VBoxContainer
var toast: PanelContainer
var toast_label: Label
var card_of := {}          # key -> PanelContainer
var card_style := {}       # key -> StyleBoxFlat

var _toast_tween: Tween
var _tip_showing := false


func _ready() -> void:
	level = Game.level_data()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_setup()
	_build_board()
	_build_top_bar()
	cards_scroll = DragScroll.new()
	add_child(cards_scroll)
	cards_box = VBoxContainer.new()
	cards_box.add_theme_constant_override("separation", 10)
	cards_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards_scroll.add_child(cards_box)
	_build_cards()
	_build_overlay()
	_build_toast()

	resized.connect(_layout)
	_layout.call_deferred()
	_refresh(false)
	var tip := str(level.get("tip", ""))
	if tip != "":
		_tip_showing = true
		_show_toast.call_deferred(tip, 0.0)
	_debug_hooks.call_deferred()


func on_back() -> void:
	Game.goto_menu()


# --- Hooks (override) ------------------------------------------------------------

## Parse the level; runs before anything is built.
func _setup() -> void:
	pass


func _title() -> String:
	if Game.is_daily:
		return "Daily " + Game.room_name()
	return Game.room_name() + " %d" % (Game.current + 1)


## Background / board nodes (drawn under everything else).
func _build_board() -> void:
	pass


## Cards for the scrolling list (use make_card()).
func _build_cards() -> void:
	pass


## Things drawn above the cards (draggable pieces...).
func _build_overlay() -> void:
	pass


func _layout() -> void:
	pass


## Update statuses/moods from the current state.
func _refresh(_animate: bool) -> void:
	pass


func _is_solved() -> bool:
	return false


func _on_restart() -> void:
	pass


## tier: 1 think, 2 nudge, 3 reveal.
func _give_hint(_tier: int) -> void:
	pass


func _clear_hint() -> void:
	pass


## Board animation when solved (guests hop...).
func _celebrate() -> void:
	pass


func _win_title() -> String:
	return "Everyone's happy!"


## Where the win panel goes (y). Default: centered.
func _win_panel_y(panel_h: float) -> float:
	return (size.y - panel_h) / 2.0


func _debug_solve() -> void:
	pass


## Store screenshots: show the puzzle part-way solved (fraction 0..1). Desktop debug only.
func _debug_partial(_fraction: float) -> void:
	pass


# --- Shell -------------------------------------------------------------------------

func _build_top_bar() -> void:
	top_bar = HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 20)
	add_child(top_bar)
	var back := IconButton.new("back")
	back.pressed.connect(on_back)
	top_bar.add_child(back)
	title_label = Label.new()
	title_label.text = _title()
	title_label.add_theme_font_override("font", UiTheme.title_font)
	title_label.add_theme_font_size_override("font_size", 56)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(title_label)
	var restart := IconButton.new("restart")
	restart.pressed.connect(func():
		if not solved:
			_clear_hint()
			_on_restart())
	top_bar.add_child(restart)
	hint_btn = IconButton.new("hint")
	hint_btn.set_meta("silent", true)   # has its own chime
	hint_btn.badge = str(FREE_HINTS)
	hint_btn.pressed.connect(_on_hint)
	top_bar.add_child(hint_btn)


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


func safe_insets() -> Vector2:
	# On desktop the "safe area" is in multi-monitor desktop coordinates; only phones need it.
	var win := get_window().size
	if not OS.has_feature("mobile") or win.y <= 0:
		return Vector2(24, 24)
	var safe := DisplayServer.get_display_safe_area()
	var k := size.y / float(win.y)
	var top := clampf(safe.position.y * k + 8.0, 24.0, 200.0)
	var bottom := clampf((win.y - safe.end.y) * k + 8.0, 24.0, 160.0)
	return Vector2(top, bottom)


## Places the top bar; returns the y just below it.
func layout_top_bar() -> float:
	var y := safe_insets().x
	top_bar.position = Vector2(SIDE, y)
	top_bar.size = Vector2(size.x - SIDE * 2, 120)
	# A wrapping label needs a fixed width, or it measures itself one word per line.
	toast_label.custom_minimum_size.x = minf(size.x - SIDE * 4, 900) - 68
	toast.reset_size()
	_place_toast()
	return y + 140


## Places the card list at y with at most max_h; returns the height used.
func layout_cards(y: float, max_h: float) -> float:
	var h := minf(cards_box.get_combined_minimum_size().y, maxf(max_h, 200.0))
	cards_scroll.position = Vector2(SIDE, y)
	cards_scroll.size = Vector2(size.x - SIDE * 2, h)
	cards_box.custom_minimum_size.x = size.x - SIDE * 2
	return h


func _place_toast() -> void:
	toast.position = Vector2((size.x - toast.size.x) / 2.0, _toast_y(toast.size.y))


## Where messages appear (override). Default: top of the screen, over the cards,
## because hints highlight things on the board and must not be covered.
func _toast_y(_h: float) -> float:
	return top_bar.position.y + top_bar.size.y + 8


# --- Cards ---------------------------------------------------------------------------

## A card with an optional guest face; returns the column to fill. Registered under `key`.
func make_card(key, guest_id := "", face := 76.0, parent: Control = null) -> VBoxContainer:
	var card := PanelContainer.new()
	var sb := (get_theme_stylebox("panel", "PanelContainer") as StyleBoxFlat).duplicate() as StyleBoxFlat
	sb.content_margin_left = 14
	sb.content_margin_right = 18
	sb.content_margin_top = 6
	sb.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", sb)
	# Touches pass on to the list, so a drag that starts on a card scrolls it. A tap counts
	# when the finger lifts without having moved the list.
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT and not cards_scroll.dragged:
			_on_card_tapped(key))
	card_of[key] = card
	card_style[key] = sb
	(parent if parent else cards_box).add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	if guest_id != "":
		var avatar := GuestAvatar.new()
		avatar.setup({"id": guest_id})
		avatar.custom_minimum_size = Vector2(face, face)
		avatar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(avatar)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	return col


## Override to react to a card tap (e.g. bounce that guest).
func _on_card_tapped(_key) -> void:
	pass


## A line with a status dot and wrapping rich text; returns the dot.
func add_line(col: VBoxContainer, bbcode: String, text_w: float, font_size := 32) -> StatusDot:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(line)
	var dot := StatusDot.new()
	dot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	line.add_child(dot)
	line.add_child(rich_text(bbcode, text_w, font_size))
	return dot


func rich_text(bbcode: String, width: float, font_size := 32) -> RichTextLabel:
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = true
	text.scroll_active = false
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(width, 0)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_theme_font_size_override("normal_font_size", font_size)
	text.add_theme_font_size_override("bold_font_size", font_size)
	text.text = bbcode
	return text


## Guest name in their color + trait tags.
func name_row(guest_id: String, font_size := 32) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name := Label.new()
	name.text = Cast.display_name(guest_id)
	name.add_theme_font_override("font", UiTheme.bold_font)
	name.add_theme_font_size_override("font_size", font_size)
	name.add_theme_color_override("font_color", Cast.ink(guest_id))
	row.add_child(name)
	for t in Cast.traits(guest_id):
		row.add_child(trait_pill(t))
	return row


func trait_pill(t: String) -> PanelContainer:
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


static func name_bb(guest_id: String, n := "") -> String:
	return "[b][color=#%s]%s[/color][/b]" % [Cast.ink(guest_id).to_html(false), n if n != "" else Cast.display_name(guest_id)]


static func trait_bb(t: String) -> String:
	return "[b][color=#%s]%s[/color][/b]" % [(Cast.TRAITS[t]["color"] as Color).darkened(0.3).to_html(false), t]


static func soft_bb(text: String) -> String:
	return "[color=#%s]%s[/color]" % [Palette.INK_SOFT.to_html(false), text]


func flash_card(key) -> void:
	if not card_style.has(key):
		return
	var sb: StyleBoxFlat = card_style[key]
	var card: PanelContainer = card_of[key]
	sb.border_color = Palette.ACCENT
	sb.set_border_width_all(6)
	card.queue_redraw()
	cards_scroll.reveal(card)
	get_tree().create_timer(1.6).timeout.connect(func():
		sb.border_color = Palette.CARD_EDGE
		sb.set_border_width_all(3)
		if is_instance_valid(card):
			card.queue_redraw())


# --- Toast ----------------------------------------------------------------------------

func show_toast(text: String, seconds: float) -> void:
	_show_toast(text, seconds)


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


func hide_toast() -> void:
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(toast, "modulate:a", 0.0, 0.2)


# --- Flow -------------------------------------------------------------------------------

## Call after every player action.
func after_change() -> void:
	if _tip_showing:
		_tip_showing = false
		hide_toast()
	_clear_hint()
	_refresh(true)
	Game.buzz(14)
	if not solved and _is_solved():
		_win()


func _on_hint() -> void:
	if solved:
		return
	hints_used += 1
	hint_presses += 1
	var left := FREE_HINTS - hints_used
	hint_btn.badge = str(left) if left > 0 else "!"
	Sfx.play("hint")
	_clear_hint()
	_give_hint(mini(hint_presses, 3))


func _stars() -> int:
	if hints_used == 0:
		return 3
	return 2 if hints_used < FREE_HINTS else 1


func _win() -> void:
	solved = true
	hide_toast()
	var s := _stars()
	Game.record_result(s)
	Game.buzz(40)
	Sfx.play("win")
	_celebrate()
	# Draw order: board pieces use z 0-3500; confetti and the panel sit above them.
	var confetti := Confetti.new()
	confetti.z_index = 4092
	add_child(confetti)
	await get_tree().create_timer(1.0).timeout
	_show_win_panel(s)


func _show_win_panel(s: int) -> void:
	var dim := ColorRect.new()
	dim.color = Color(Palette.INK, 0.0)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.z_index = 10   # above the background, below the board pieces: the solved board stays lit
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
	title.text = _win_title()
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
		next_btn.pressed.connect(func(): Game.goto_level(Game.current_type, Game.current + 1))
		buttons.add_child(next_btn)
	else:
		var done := Label.new()
		done.text = "A new daily puzzle comes tomorrow!" if Game.is_daily else "That's every %s puzzle for now!" % Game.room_name()
		done.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(done)

	panel.reset_size()
	panel.position = Vector2((size.x - panel.size.x) / 2.0, _win_panel_y(panel.size.y))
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
			st.tween_callback(Sfx.play.bind("star", 1.0 + i * 0.16))


func _debug_hooks() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if Game.debug_args.has("solve"):
		_debug_solve()
	if Game.debug_args.has("partial"):
		_debug_partial(float(Game.debug_args["partial"]))
	if Game.debug_args.has("hint"):
		for i in int(Game.debug_args["hint"]):
			_on_hint()
