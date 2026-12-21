extends Node
## End-to-end QA bot: plays the whole game through real input events (mouse = touch on phones)
## and checks what happens: menu, every level of every room, hints, restart, back, wrong
## guesses, the daily puzzle and settings. Screenshots go to --bot_out.
## Run (desktop, not headless):
##   godot --path game --resolution 720x1544 -- --bot [--bot_out=DIR]   (default: builds/qa/bot)
## Wipes the desktop save (stars) first.

var out_dir := ProjectSettings.globalize_path("res://").path_join("../builds/qa/bot").simplify_path()
var fails: Array[String] = []
var passes := 0
var _t0 := 0


func _ready() -> void:
	# Someone may be using the PC meanwhile: the real mouse must not reach this window (its
	# clicks and moves land between the bot's simulated taps). Clicks pass through to whatever
	# is behind it; the bot's own input is pushed straight into the viewport.
	DisplayServer.window_set_mouse_passthrough(PackedVector2Array([Vector2.ZERO, Vector2(1, 0), Vector2(0, 1)]))
	out_dir = str(Game.debug_args.get("bot_out", out_dir))
	DirAccess.make_dir_recursive_absolute(out_dir)
	_t0 = Time.get_ticks_msec()
	# A broken step (null node...) stops its coroutine; don't hang forever.
	get_tree().create_timer(900.0).timeout.connect(func():
		print("QA BOT: TIMEOUT, stuck after %d passed, %d failed" % [passes, fails.size()])
		get_tree().quit(2))
	_run.call_deferred()


# --- Plumbing -----------------------------------------------------------------------------

func check(cond: bool, msg: String) -> void:
	if cond:
		passes += 1
		print("  ok   ", msg)
	else:
		fails.append(msg)
		print("  FAIL ", msg)


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func frames(n := 2) -> void:
	for i in n:
		await get_tree().process_frame


func scene() -> Node:
	return get_tree().current_scene


func shot(name: String) -> void:
	await frames(2)
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])


func _mouse(p: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = p
	e.global_position = p
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	get_viewport().push_input(e, true)


func _move(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(e, true)


func tap(p: Vector2) -> void:
	_mouse(p, true)
	await frames(1)
	_mouse(p, false)
	await frames(2)


func tap_node(c: Control) -> void:
	await tap(c.get_global_rect().get_center())


func drag(a: Vector2, b: Vector2, steps := 8) -> void:
	_mouse(a, true)
	await frames(1)
	for i in range(1, steps + 1):
		_move(a.lerp(b, float(i) / steps))
		await frames(1)
	_mouse(b, false)
	await frames(2)


## A slow drag that rests before the finger lifts (no flick, so no glide).
func slow_drag(a: Vector2, b: Vector2, steps := 15) -> void:
	_mouse(a, true)
	await frames(1)
	for i in range(1, steps + 1):
		_move(a.lerp(b, float(i) / steps))
		await frames(1)
	await wait(0.2)
	_mouse(b, false)
	await frames(2)


## Finger goes down, slides away and comes back, then lifts where it started.
func wiggle(a: Vector2, d: Vector2) -> void:
	_mouse(a, true)
	await frames(1)
	for f in [0.33, 0.66, 1.0, 0.66, 0.33, 0.0]:
		_move(a + d * f)
		await frames(1)
	await wait(0.1)
	_mouse(a, false)
	await frames(2)


func find_all(root: Node, pred: Callable) -> Array:
	var out := []
	for c in root.get_children():
		if pred.call(c):
			out.append(c)
		out.append_array(find_all(c, pred))
	return out


func find_button(text_prefix: String) -> Button:
	var hits := find_all(get_tree().root, func(n): return n is Button and n.is_visible_in_tree() and str(n.text).begins_with(text_prefix))
	return hits[0] if not hits.is_empty() else null


## After a scene change: wait until the fade is over (it swallows taps by design), however slow the PC is.
func settle() -> void:
	await wait(0.3)
	while Game._busy:
		await frames(1)
	await wait(0.25)


func goto_next_level() -> void:
	var next := find_button("Next")
	check(next != null, "win panel has a Next button")
	if next:
		await tap_node(next)
		await settle()


func press_hint(s: Node) -> void:
	await tap_node(s.hint_btn)
	await wait(0.15)


func win_wait(s: Node, label: String) -> void:
	check(s.solved, "%s: solved" % label)
	await wait(1.4)
	await shot(label + "_win")


# --- Script ---------------------------------------------------------------------------------

func _run() -> void:
	Game.reset_progress()
	Game.goto_menu()
	await wait(1.0)
	await test_menu()
	await play_room_seating()
	await test_floor_unlock()
	await play_room_fibbing()
	await play_room_lock()
	await play_room_library()
	await test_daily()
	await test_settings()
	print("\nQA BOT: %d passed, %d failed (%.0f s)" % [passes, fails.size(), (Time.get_ticks_msec() - _t0) / 1000.0])
	for f in fails:
		print("  - ", f)
	get_tree().quit(1 if fails.size() > 0 else 0)


func inn_view() -> Control:
	var hits := find_all(scene(), func(n): return n.has_signal("room_tapped"))
	return hits[0] if not hits.is_empty() else null


func tap_room(type: String) -> void:
	var inn := inn_view()
	var r: Rect2 = inn._rooms.get(type, Rect2())
	if r.size == Vector2.ZERO:
		# Locked floor: tap where the room is drawn anyway (it must do nothing).
		await tap(inn.get_global_rect().position + Vector2(inn.size.x * 0.3, 200))
		return
	await tap(inn.get_global_rect().position + r.get_center())
	await wait(0.2)


func level_tiles() -> Array:
	return find_all(scene(), func(n): return n is Button and "number" in n and "locked" in n)


func test_menu() -> void:
	print("\n== Menu")
	check(scene().scene_file_path == Game.MENU_SCENE, "menu is the first screen")
	check(not Game.floor_unlocked(1), "first floor is locked with 0 stars")
	await shot("menu_start")
	await tap_room("library")
	check(scene()._sheet == null, "tapping a locked room opens nothing")
	await tap_room("seating")
	check(scene()._sheet != null, "tapping the Dining Room opens its level sheet")
	var tiles := level_tiles()
	check(tiles.size() == Game.pack("seating").size(), "Dining Room sheet shows all %d levels" % Game.pack("seating").size())
	check(tiles.size() > 1 and tiles[1].disabled, "level 2 is locked at first")
	await shot("menu_sheet")
	Game._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await frames(3)
	check(scene()._sheet == null or not is_instance_valid(scene()._sheet), "back button closes the level sheet")
	# A finger that slides (to scroll) is not a tap: no room opens, no level starts.
	var inn := inn_view()
	var room_c: Vector2 = inn.get_global_rect().position + (inn._rooms["seating"] as Rect2).get_center()
	await wiggle(room_c, Vector2(0, 80))
	check(scene()._sheet == null, "sliding a finger over a room doesn't open it")
	await tap_room("seating")
	var tile0: Button = level_tiles()[0]
	await wiggle(tile0.get_global_rect().get_center(), Vector2(0, 80))
	await wait(0.3)
	check(scene().scene_file_path == Game.MENU_SCENE and scene()._sheet != null, "sliding a finger on a level tile doesn't start the level")
	check(is_equal_approx(tile0.scale.x, 1.0), "the slid-on tile springs back to full size")
	await tap_node(tile0)
	await settle()
	check(scene().scene_file_path == Game.ROOMS["seating"]["scene"], "a plain tap on the same tile still opens the level")
	await tap_node(scene().top_bar.get_child(0))
	await settle()
	await tap_room("seating")
	await tap_node(level_tiles()[0])
	await settle()
	check(scene().scene_file_path == Game.ROOMS["seating"]["scene"] and Game.current == 0, "tile 1 opens Dining Room 1")


# --- Dining Room ------------------------------------------------------------------------------

## Finger position that drops guest g's feet exactly on seat s (see seating_screen._seat_at).
func seat_finger(s: Node, seat: int) -> Vector2:
	return s.room.seat_points[seat] - Vector2(0, s._T * 0.37)


func guest_grab(s: Node, g: int) -> Vector2:
	var t: Control = s.tokens[g]
	return t.position + Vector2(s._T * 0.5, s._T * 0.55)


func seat_guest(s: Node, g: int, seat: int) -> void:
	await drag(guest_grab(s, g), seat_finger(s, seat))
	await wait(0.3)


## A full valid seating that keeps everyone already placed.
func seating_target(s: Node) -> PackedInt32Array:
	for sol in SeatingLogic.new(s.puzzle).solutions([], 60):
		var ok := true
		for g in s.pos.size():
			if s.pos[g] >= 0 and s.pos[g] != sol[g]:
				ok = false
		if ok:
			return sol
	return s.puzzle.solution


func finish_seating(s: Node) -> void:
	var target := seating_target(s)
	for g in s.pos.size():
		if s.pos[g] != target[g]:
			await seat_guest(s, g, target[g])
			if not s.solved:
				check(s.pos[g] == target[g], "%s: drag puts %s on seat %d" % [s.title_label.text, s._gname(g), target[g]])


func play_room_seating() -> void:
	print("\n== Dining Room")
	for i in Game.pack("seating").size():
		var s := scene()
		var label := "s%02d" % (i + 1)
		check(Game.current_type == "seating" and Game.current == i, "%s: level opened" % label)
		await wait(0.3)
		var want_stars := 3
		match i:
			0:
				# Tap without moving: nothing moves. Drop on the wall: back to the rug. Swap.
				var g0: Control = s.tokens[0]
				var before := g0.position
				await tap(guest_grab(s, 0))
				await wait(0.3)
				check(s.pos[0] == -1 and g0.position.distance_to(before) < 2, "s01: a tap doesn't move the guest")
				await drag(guest_grab(s, 0), Vector2(s.size.x / 2, 300))
				await wait(0.3)
				check(s.pos[0] == -1, "s01: dropping on the wall sends the guest back to the rug")
				await seat_guest(s, 0, 1)
				check(s.pos[0] == 1, "s01: guest lands on the stool")
				await seat_guest(s, 1, 1)
				check(s.pos[1] == 1 and s.pos[0] == -1, "s01: dropping on a taken stool swaps (other guest back to the rug)")
				await seat_guest(s, 0, 0)
				await seat_guest(s, 1, 2)
				check(s.pos[1] == 2 and s.pos[0] == 0, "s01: moving a seated guest to another stool")
				# A near miss still lands: 0.6 of a token off to the side.
				await drag(guest_grab(s, 1), seat_finger(s, 2) + Vector2(s._T * 0.55, s._T * 0.2))
				await wait(0.3)
				check(s.pos[1] == 2, "s01: a slightly-off drop still catches the stool")
			2:
				await press_hint(s)
				check(s.toast.modulate.a > 0.0 and s.toast_label.text != "", "s03: hint 1 shows a message")
				check(not ("sits here" in s.toast_label.text), "s03: hint 1 doesn't seat anyone")
				print("       hint1: ", s.toast_label.text)
				var named := 0
				for g in s.puzzle.guest_count():
					named = maxi(named, s.toast_label.text.count(s._gname(g)))
				check(named <= 1, "s03: hint 1 doesn't name the same guest twice")
				want_stars = 2
			4:
				for k in 3:
					await press_hint(s)
					print("       hint%d: %s" % [k + 1, s.toast_label.text])
				var seated := 0
				for p in s.pos:
					seated += int(p >= 0)
				check(seated == 1, "s05: hint 3 seats exactly one guest")
				check(s.hint_btn.badge == "!", "s05: badge shows ! after 3 hints")
				want_stars = 1
			6:
				# A mistake: put someone on a stool that can't work, then ask for help.
				var sol := seating_target(s)
				var wrong := -1
				for seat in s.puzzle.seat_count():
					if seat != sol[2]:
						wrong = seat
						break
				await seat_guest(s, 2, wrong)
				await press_hint(s)
				print("       mistake hint1: ", s.toast_label.text)
				await press_hint(s)
				print("       mistake hint2: ", s.toast_label.text)
				await shot("s07_mistake_hint2")
				await press_hint(s)
				print("       mistake hint3: ", s.toast_label.text)
				want_stars = 1
			7:
				await seat_guest(s, 0, 0)
				await seat_guest(s, 1, 1)
				await tap_node(s.top_bar.get_child(2))
				await wait(0.3)
				check(s.pos.count(-1) == s.pos.size(), "s08: restart sends everyone back to the rug")
			8:
				# Leave mid-level with the back button and come back through the menu.
				await seat_guest(s, 0, 0)
				await tap_node(s.top_bar.get_child(0))
				await settle()
				check(scene().scene_file_path == Game.MENU_SCENE, "s09: back button returns to the menu")
				await tap_room("seating")
				await tap_node(level_tiles()[8])
				await settle()
				s = scene()
				check(Game.current == 8 and s.pos.count(-1) == s.pos.size(), "s09: reopening starts fresh")
			11:
				await shot("s12_start")
			22:
				await test_card_scroll(s, label)   # the longest wish list (tools/list_room.gd)
		await finish_seating(s)
		await win_wait(s, label)
		check(Game.stars("seating", i) == want_stars, "%s: %d stars saved (got %d)" % [label, want_stars, Game.stars("seating", i)])
		if i < Game.pack("seating").size() - 1:
			await goto_next_level()
		else:
			check(find_button("Next") == null, "s12: last level has no Next button")


## A long wish list scrolls with the finger, starting on a card or not; a drag is not a tap;
## a flick glides on; tapping a cut-off card glides it into view (no jump).
func test_card_scroll(s: Node, label: String) -> void:
	var sc: DragScroll = s.cards_scroll
	var room: float = sc.get_v_scroll_bar().max_value - sc.get_v_scroll_bar().page
	check(room > 120, "%s: the wish list is longer than its space (%d px more)" % [label, room])
	var r := sc.get_global_rect()
	var flashed := func() -> int:
		var n := 0
		for k in s.card_style:
			n += int((s.card_style[k] as StyleBoxFlat).border_width_top > 3)
		return n
	await shot(label + "_list_top")

	# Slow drag up, starting on a card: the list follows the finger and stops when it stops.
	var a := Vector2(r.get_center().x, r.end.y - 60)
	var dist := minf(260.0, r.size.y - 120)
	await slow_drag(a, a - Vector2(0, dist))
	var want := minf(room, dist - DragScroll.SLOP)
	check(absf(sc.scroll_vertical - want) < 30, "%s: dragging a card scrolls the list with the finger (%d, want ~%d)" % [label, sc.scroll_vertical, want])
	await wait(0.4)
	check(absf(sc.scroll_vertical - want) < 30, "%s: a slow drag doesn't glide on" % label)
	check(flashed.call() == 0 and s.pos.count(-1) == s.pos.size(), "%s: a drag is not a tap (no card flashes, nobody moves)" % label)
	await shot(label + "_list_dragged")

	# Flick down: the list keeps gliding after the finger lifts, then stops.
	var at := sc.scroll_vertical
	await drag(a - Vector2(0, dist), a - Vector2(0, dist - 120), 4)
	var lifted := sc.scroll_vertical
	await wait(0.8)
	check(lifted < at and sc.scroll_vertical < lifted - 20, "%s: a flick glides on (%d -> %d -> %d)" % [label, at, lifted, sc.scroll_vertical])
	var settled := sc.scroll_vertical
	await wait(0.3)
	check(sc.scroll_vertical == settled, "%s: the glide comes to a stop" % label)
	await slow_drag(a - Vector2(0, dist), a)   # back to the top
	await wait(0.2)

	# Tap a card that is cut off at the bottom: it glides fully into view and flashes.
	var cut = null
	var cut_y := INF
	for k in s.card_of:
		var cr: Rect2 = (s.card_of[k] as Control).get_global_rect()
		if cr.end.y > r.end.y + 4 and cr.position.y < cut_y:
			cut = k
			cut_y = cr.position.y
	check(cut != null, "%s: a wish card is cut off at the bottom" % label)
	if cut == null:
		return
	sc.scroll_vertical = clampi(sc.scroll_vertical + int(cut_y - (r.end.y - 50)), 0, int(room))   # 50 px of it showing
	await frames(2)
	var card: Control = s.card_of[cut]
	var before := sc.scroll_vertical
	await tap(Vector2(card.get_global_rect().get_center().x, card.get_global_rect().position.y + 20))
	await frames(3)
	var mid := sc.scroll_vertical
	await wait(0.6)
	var cr2 := card.get_global_rect()
	check(cr2.end.y <= r.end.y + 1 and cr2.position.y >= r.position.y - 1, "%s: a tapped cut-off card comes fully into view" % label)
	check(mid > before and mid < sc.scroll_vertical, "%s: it glides there, no jump (%d -> %d -> %d)" % [label, before, mid, sc.scroll_vertical])
	check(flashed.call() == 1, "%s: the tapped card flashes" % label)
	await shot(label + "_list_tapped")
	await slow_drag(a - Vector2(0, dist), a)
	await wait(1.6)   # flash over


func test_floor_unlock() -> void:
	print("\n== First floor")
	var levels := find_button("Levels")
	await tap_node(levels)
	await settle()
	check(Game.total_stars() >= 12 and Game.floor_unlocked(1), "first floor opens at 12+ stars (have %d)" % Game.total_stars())
	await shot("menu_floor_open")


# --- Lobby ------------------------------------------------------------------------------------

func suspect_point(s: Node, k: int) -> Vector2:
	var t: Control = s.tokens[k]
	return t.position + t.size * 0.5


func set_mark(s: Node, k: int, want: int) -> void:
	for n in 3:
		if s.marks[k] == want:
			return
		await tap(suspect_point(s, k))
		await wait(0.05)


func accuse(s: Node, k: int) -> void:
	var m: Control = s.magnifier
	await drag(m.position + m.size * 0.5, suspect_point(s, k))
	await wait(0.3)


func play_room_fibbing() -> void:
	print("\n== Lobby")
	await tap_room("fibbing")
	await tap_node(level_tiles()[0])
	await settle()
	for i in Game.pack("fibbing").size():
		var s := scene()
		var label := "f%02d" % (i + 1)
		check(Game.current_type == "fibbing" and Game.current == i, "%s: level opened" % label)
		var sol: Dictionary = s.puzzle.solution
		var want_stars := 3
		match i:
			0:
				await accuse(s, sol["culprit"])
				check(s.accused == sol["culprit"] and not s.solved, "f01: accusing alone doesn't close the case")
				await wait(0.3)
				print("       after accusing first: '%s' (visible %s)" % [s.toast_label.text, s.toast.modulate.a > 0.5])
				check(s.toast.modulate.a > 0.5 and "mark everyone" in s.toast_label.text, "f01: accusing before marking says what's missing")
				await shot("f01_accused_first")
				await accuse(s, (sol["culprit"] + 1) % s.puzzle.count())
				check(s.accused == (sol["culprit"] + 1) % s.puzzle.count(), "f01: the magnifier can be moved to someone else")
			2:
				await accuse(s, (sol["culprit"] + 1) % s.puzzle.count())
				await press_hint(s)
				print("       wrong-accuse hint1: ", s.toast_label.text)
				want_stars = 2
			4:
				for k in 2:
					await press_hint(s)
					print("       hint%d: %s" % [k + 1, s.toast_label.text])
				check(not s.solved and s.accused == -1, "f05: hints 1-2 don't accuse anyone")
				want_stars = 2
		for k in s.puzzle.count():
			await set_mark(s, k, LobbyView.Mark.FIB if sol["liars"].has(k) else LobbyView.Mark.TRUTH)
		if i == 0 or i == 3:
			print("       all marked, culprit not accused yet: '%s'" % s.toast_label.text)
		await accuse(s, sol["culprit"])
		await win_wait(s, label)
		check(Game.stars("fibbing", i) == want_stars, "%s: %d stars saved (got %d)" % [label, want_stars, Game.stars("fibbing", i)])
		if i < Game.pack("fibbing").size() - 1:
			await goto_next_level()
	await tap_node(find_button("Levels"))
	await settle()


# --- Safe ---------------------------------------------------------------------------------------

func set_dial(d: Control, v: int) -> void:
	var r := d.get_global_rect()
	var up := posmod(v - d.value, 10)
	var p := r.position + Vector2(r.size.x / 2, r.size.y * (0.25 if up <= 5 else 0.75))
	for n in (up if up <= 5 else 10 - up):
		await tap(p)


func try_code(s: Node, code: Array) -> void:
	for i in code.size():
		await set_dial(s.dials[i], code[i])
	await tap_node(s.try_btn)
	await wait(0.2)


func play_room_lock() -> void:
	print("\n== Safe")
	await tap_room("lock")
	await tap_node(level_tiles()[0])
	await settle()
	for i in Game.pack("lock").size():
		var s := scene()
		var label := "k%02d" % (i + 1)
		check(Game.current_type == "lock" and Game.current == i, "%s: level opened" % label)
		var sol := Array(s.puzzle.solution)
		var want_stars := 3
		match i:
			0:
				await tap_node(s.try_btn)
				check(not s.solved and "different" in s.toast_label.text, "k01: 0-0-0 is refused (digits must differ)")
				await try_code(s, [1, 2, 3])
				var reds: int = s.clue_dots.filter(func(d): return d.status == StatusDot.BROKEN).size()
				check(not s.solved and reds > 0, "k01: a wrong code turns some clues red (%d)" % reds)
				await shot("k01_wrong_try")
				await set_dial(s.dials[0], 2)
				check(s.clue_dots.all(func(d): return d.status == StatusDot.PENDING), "k01: moving a dial greys the clue results again")
				var d0: Control = s.dials[0]
				var v0: int = d0.value
				var r := d0.get_global_rect()
				await drag(r.get_center(), r.get_center() - Vector2(0, r.size.y * 0.6), 10)
				check(d0.value == posmod(v0 + 2, 10), "k01: swiping up rolls the dial (+2: %d -> %d)" % [v0, d0.value])
				var pad: Control = s.notepad
				await tap(pad.get_global_rect().position + Vector2(pad.size.x * 0.05, pad.size.y / 2))
				check(pad.notes[0] == NotePad.CROSSED, "k01: tapping 0 on the notepad crosses it out")
			2:
				for k in 3:
					await press_hint(s)
					print("       hint%d: %s" % [k + 1, s.toast_label.text])
				await shot("k03_hint3")
				var locked: Array = s.dials.filter(func(d): return d.locked)
				check(locked.size() == 1 and s.dials[0].value == sol[0], "k03: hint 3 sets and locks the first dial")
				var before: int = s.dials[0].value
				await tap(s.dials[0].get_global_rect().get_center() - Vector2(0, 20))
				check(s.dials[0].value == before, "k03: a locked dial can't be turned")
				want_stars = 1
			5:
				await press_hint(s)
				await press_hint(s)
				var notes: Array = s.notepad.notes
				print("       hint2 notepad: crossed %s circled %s (code %s)" % [
					str(range(10).filter(func(d): return notes[d] == NotePad.CROSSED)),
					str(range(10).filter(func(d): return notes[d] == NotePad.CIRCLED)), str(sol)])
				print("       hint2 text: ", s.toast_label.text)
				var circled: int = range(10).filter(func(d): return notes[d] == NotePad.CIRCLED).size()
				check(circled < sol.size(), "k06: hint 2 doesn't circle the whole code")
				await shot("k06_hint2")
				want_stars = 2
		await try_code(s, sol)
		await win_wait(s, label)
		check(Game.stars("lock", i) == want_stars, "%s: %d stars saved (got %d)" % [label, want_stars, Game.stars("lock", i)])
		if i < Game.pack("lock").size() - 1:
			await goto_next_level()
	await tap_node(find_button("Levels"))
	await settle()


# --- Library -----------------------------------------------------------------------------------

func spell(s: Node, word: String) -> void:
	for ch in word:
		for t in s.letter_tiles:
			if t.visible and t.value == ch:
				await tap_node(t)
				break


func play_room_library() -> void:
	print("\n== Library")
	await tap_room("library")
	await tap_node(level_tiles()[0])
	await settle()
	for i in Game.pack("library").size():
		var s := scene()
		var label := "b%02d" % (i + 1)
		check(Game.current_type == "library" and Game.current == i, "%s: level opened" % label)
		var want_stars := 3
		if s.kind == "riddle":
			if i == 4:
				# A wrong word costs a star; tapping the slots takes the letters back.
				var wrong := ""
				for t in s.letter_tiles:
					if wrong.length() < s.answer.length():
						wrong += str(t.value)
				if wrong == s.answer:
					wrong = wrong.reverse()
				await spell(s, wrong)
				check(not s.solved and s.hints_used == 1, "b05: a wrong word costs a star")
				for k in s.slots.size():
					await tap_node(s.slots[k])
				check(s._slot_src.count(-1) == s.slots.size(), "b05: tapping slots takes the letters back")
				await press_hint(s)
				print("       hint after 1 wrong word: ", s.toast_label.text)
				check(s.toast_label.text == str(s.level["nudge"]), "b05: first hint after a wrong word is the gentle nudge")
				want_stars = 2   # one wrong word + one hint
			await spell(s, s.answer)
		else:
			if i == 3:
				var wrong: int = (s.pattern.answer + 1) % 4
				await tap_node(s.option_tiles[wrong])
				check(s.option_tiles[wrong].crossed and not s.solved, "b04: a wrong tile is crossed out")
				await tap_node(s.option_tiles[wrong])
				check(s.hints_used == 1, "b04: tapping a crossed tile again costs nothing")
				want_stars = 2
			if i == 9:
				var w1: int = (s.pattern.answer + 1) % 4
				var w2: int = (s.pattern.answer + 2) % 4
				await tap_node(s.option_tiles[w1])
				await tap_node(s.option_tiles[w2])
				await press_hint(s)
				print("       hint after 2 wrong tiles: ", s.toast_label.text)
				check(not s.solved, "b10: first hint press after 2 wrong guesses doesn't give the answer away")
				want_stars = 1
			await tap_node(s.option_tiles[s.pattern.answer])
		await win_wait(s, label)
		check(Game.stars("library", i) == want_stars, "%s: %d stars saved (got %d)" % [label, want_stars, Game.stars("library", i)])
		if i < Game.pack("library").size() - 1:
			await goto_next_level()
	await tap_node(find_button("Levels"))
	await settle()


# --- Daily & settings ------------------------------------------------------------------------------

func test_daily() -> void:
	print("\n== Daily")
	var btn := find_button("Daily puzzle")
	check(btn != null, "menu shows the daily puzzle button")
	var t0 := Time.get_ticks_msec()
	await tap_node(btn)
	await wait(1.0)
	var s := scene()
	print("       daily %s opened in ~%d ms" % [Game.current_type, Time.get_ticks_msec() - t0])
	check(Game.is_daily and s.title_label.text.begins_with("Daily"), "daily opens with a Daily title")
	await shot("daily_start")
	match Game.current_type:
		"seating":
			await finish_seating(s)
		"fibbing":
			for k in s.puzzle.count():
				await set_mark(s, k, LobbyView.Mark.FIB if s.puzzle.solution["liars"].has(k) else LobbyView.Mark.TRUTH)
			await accuse(s, s.puzzle.solution["culprit"])
		"lock":
			await try_code(s, Array(s.puzzle.solution))
		"library":
			if s.kind == "riddle":
				await spell(s, s.answer)
			else:
				await tap_node(s.option_tiles[s.pattern.answer])
	await win_wait(s, "daily")
	check(find_button("Next") == null, "daily win has no Next button")
	check(Game.daily_done() and Game.daily_streak() == 1, "daily marked done, streak 1 (got %d)" % Game.daily_streak())
	await tap_node(find_button("Levels"))
	await settle()
	var again := find_button("Daily puzzle")
	check(again != null and "solved" in again.text, "menu shows the daily as solved: %s" % (again.text.replace("\n", " | ") if again else "?"))
	await shot("menu_daily_done")


func test_settings() -> void:
	print("\n== Settings")
	var gears := find_all(scene(), func(n): return n is IconButton and n.icon_name == "gear")
	await tap_node(gears[0])
	await wait(0.2)
	var vib := find_button("Vibration")
	check(vib != null, "settings sheet opens")
	var was := Game.haptics_on()
	await tap_node(vib)
	check(Game.haptics_on() != was and vib.text.ends_with("Off" if was else "On"), "vibration toggles: %s" % vib.text)
	await tap_node(vib)
	check(Sfx._music.playing == Game.music_on(), "music plays when Music is on")
	var mus := find_button("Music")
	await tap_node(mus)
	check(not Game.music_on() and not Sfx._music.playing and mus.text.ends_with("Off"), "Music: Off stops the music")
	await tap_node(mus)
	check(Game.music_on() and Sfx._music.playing, "Music: On starts it again")
	var snd := find_button("Sound")
	await tap_node(snd)
	check(not Game.sound_on() and snd.text.ends_with("Off"), "Sound: Off")
	await tap_node(snd)
	check(Game.sound_on(), "Sound: On again")
	await shot("settings")
	var reset := find_button("Reset progress")
	await tap_node(reset)
	check(Game.total_stars() > 0 and reset.text.begins_with("Tap again"), "first reset tap only asks again")
	await tap_node(reset)
	await settle()
	check(Game.total_stars() == 0 and not Game.floor_unlocked(1), "second tap erases the stars and locks the first floor")
	check(Game.haptics_on() == was, "settings survive a reset")
