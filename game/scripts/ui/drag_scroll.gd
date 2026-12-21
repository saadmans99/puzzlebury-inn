class_name DragScroll
extends ScrollContainer
## A vertical list that follows the finger: drag anywhere on it (cards, buttons, empty space)
## and it moves with you, then glides to a stop after a flick. A touch is only a tap when the
## finger stays put: once the list moves, nothing under the finger gets "tapped".
##
## Godot's own touch scrolling never hears about a drag that starts on a card or a button
## (they keep the touch to themselves), so this one listens to them too.

const SLOP := 18.0          # how far a finger may wander and still be a tap (canvas pixels)
const GLIDE_TIME := 0.32    # how long a flick keeps gliding (time constant, seconds)
const MIN_SPEED := 30.0     # px/s: a glide slower than this stops

## True once the list moved during the current (or last) touch. Tap handlers check it on release.
var dragged := false

var _down := false
var _from_y := 0.0          # finger y where following started
var _from_pos := 0.0        # scroll position then
var _pos := 0.0             # exact scroll position (scroll_vertical is whole pixels)
var _speed := 0.0           # glide speed, px/s
var _samples: Array[Vector2] = []   # (time s, finger y) of recent moves, to measure a flick
var _tween: Tween


func _init() -> void:
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	scroll_hint_mode = SCROLL_HINT_MODE_TOP_AND_BOTTOM   # soft shade at an edge with more beyond it
	set_process(false)


## Buttons keep touches to themselves: call once the content is built (deferred is fine),
## so a drag that starts on a button scrolls the list too.
func track_buttons(node: Node = self) -> void:
	for c in node.get_children():
		if c is BaseButton and not (c as BaseButton).gui_input.is_connected(_touch):
			(c as BaseButton).gui_input.connect(_touch)
		track_buttons(c)


## Glides (rather than jumps) until `c` is fully in view, clear of the edge shades;
## a tall one shows its top.
func reveal(c: Control, margin := 30.0) -> void:
	if not is_instance_valid(c) or not is_inside_tree():
		return
	var top := c.global_position.y - global_position.y + scroll_vertical - margin
	var bottom := top + c.size.y + margin * 2.0
	var target := float(scroll_vertical)
	if bottom > target + size.y:
		target = bottom - size.y
	if top < target:
		target = top
	target = clampf(target, 0.0, _max())
	if absf(target - scroll_vertical) < 1.0:
		return
	_stop()
	_tween = create_tween()
	_tween.tween_method(_set_pos, float(scroll_vertical), target, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _gui_input(e: InputEvent) -> void:
	if _touch(e):
		accept_event()   # handled here, so the built-in touch scrolling doesn't scroll twice


## Returns true if the event was a touch for the list (the wheel and the rest pass through).
func _touch(e: InputEvent) -> bool:
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return false
		if mb.pressed:
			# A touch that catches a moving list just stops it; it isn't a tap.
			dragged = is_processing() or (_tween != null and _tween.is_running())
			_stop()
			_down = true
			_from_y = mb.global_position.y
			_from_pos = scroll_vertical
			_samples.clear()
			_sample(mb.global_position.y)
		elif _down:
			_down = false
			if dragged:
				_cancel_presses(self)   # runs before the button sees the release: no click
				_sample(mb.global_position.y)
				_glide()
		return true
	if e is InputEventMouseMotion and _down:
		var y := (e as InputEventMouseMotion).global_position.y
		if not dragged and absf(y - _from_y) > SLOP:
			dragged = true
			_from_y = y          # follow from here, so the list doesn't jump by the slop
			_from_pos = _pos
			_cancel_presses(self)
		if dragged:
			_set_pos(_from_pos + (_from_y - y))
			_sample(y)
		return true
	return false


func _process(delta: float) -> void:
	_set_pos(_pos + _speed * delta)
	_speed *= exp(-delta / GLIDE_TIME)
	if absf(_speed) < MIN_SPEED or _pos <= 0.0 or _pos >= _max():
		_stop()


func _set_pos(p: float) -> void:
	_pos = clampf(p, 0.0, _max())
	scroll_vertical = roundi(_pos)


func _max() -> float:
	var bar := get_v_scroll_bar()
	return maxf(0.0, bar.max_value - bar.page)


func _sample(y: float) -> void:
	var now := Time.get_ticks_usec() / 1000000.0
	_samples.append(Vector2(now, y))
	while _samples.size() > 2 and now - _samples[0].x > 0.1:
		_samples.pop_front()


## Flick speed from the last ~0.1 s of finger moves; a finger that rested first doesn't glide.
func _glide() -> void:
	var first := _samples[0]
	var last := _samples[_samples.size() - 1]
	var dt := last.x - first.x
	var rested := _samples.size() >= 2 and last.x - _samples[_samples.size() - 2].x > 0.08
	if dt < 0.008 or rested:
		return
	_speed = clampf((first.y - last.y) / dt, -9000.0, 9000.0)
	if absf(_speed) > MIN_SPEED * 4.0:
		set_process(true)


func _stop() -> void:
	set_process(false)
	_speed = 0.0
	_pos = scroll_vertical
	if _tween:
		_tween.kill()
		_tween = null


## A button held under the finger must not click when the finger lifts after a scroll.
func _cancel_presses(node: Node) -> void:
	for c in node.get_children():
		if c is BaseButton:
			var b := c as BaseButton
			var mode := b.get_draw_mode()
			if not b.disabled and (mode == BaseButton.DRAW_PRESSED or mode == BaseButton.DRAW_HOVER_PRESSED):
				b.disabled = true    # resets the press in progress
				b.disabled = false
				b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.12)   # undo the squish
		_cancel_presses(c)
