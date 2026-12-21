extends Node
## Renders the app's own art with the game's drawing code: launcher icons (legacy + adaptive
## foreground/background/monochrome) and the boot splash. Desktop only, needs a window:
##   godot --path game -- --tool=res://tools/render_art.gd
## Writes into res://art/icons/ and quits.

const OUT := "res://art/icons/"
const BUBBLE := Color("#f6c445")


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	await _render("icon_1024", Vector2i(1024, 1024), true, func(cv: Control): _icon(cv, 1024.0, true, true))
	await _render("icon_192", Vector2i(192, 192), true, func(cv: Control): _icon(cv, 192.0, true, true))
	# Adaptive icon: the launcher masks it (circle, squircle...); keep the art in the middle ~2/3.
	await _render("adaptive_fg_432", Vector2i(432, 432), true, func(cv: Control): _icon(cv, 432.0, false, true, 0.74))
	await _render("adaptive_bg_432", Vector2i(432, 432), false, func(cv: Control): _background(cv, 432.0, false))
	await _render("adaptive_mono_432", Vector2i(432, 432), true, func(cv: Control): _mono(cv, 432.0))
	await _render("splash", Vector2i(900, 900), true, func(cv: Control): _splash(cv, 900.0))
	await _render("feature_1024x500", Vector2i(1024, 500), false, func(cv: Control): _feature(cv))
	# Web app (home-screen) icons: full squares, the phone rounds the corners itself.
	for px in [144, 180, 512]:
		await _render("pwa_%d" % px, Vector2i(px, px), false, func(cv: Control):
			_background(cv, float(px), false)
			_icon(cv, float(px), false, true, 0.9))
	print("art written to ", ProjectSettings.globalize_path(OUT))
	get_tree().quit(0)


## Draws `build` into an offscreen viewport and saves it as PNG.
func _render(name: String, px: Vector2i, transparent: bool, build: Callable) -> void:
	var vp := SubViewport.new()
	vp.size = px
	vp.transparent_bg = transparent
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var cv := Control.new()
	cv.size = Vector2(px)
	vp.add_child(cv)
	build.call(cv)
	for i in 4:
		await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	if name.contains("mono"):
		# Themed icons use alpha only: dark parts become holes.
		img.convert(Image.FORMAT_RGBA8)
		for y in img.get_height():
			for x in img.get_width():
				var col := img.get_pixel(x, y)
				if col.a > 0.0:
					var a := col.a * clampf(col.v * 1.4 - 0.2, 0.0, 1.0)
					img.set_pixel(x, y, Color(1, 1, 1, a) if a > 0.01 else Color(0, 0, 0, 0))
	img.save_png(ProjectSettings.globalize_path(OUT + name + ".png"))
	print("  ", name)
	vp.queue_free()


func _background(cv: Control, s: float, rounded: bool) -> void:
	cv.draw.connect(func():
		var r := Rect2(Vector2.ZERO, Vector2(s, s))
		var pts := DrawUtil.rounded_rect(r, s * 0.22, 10) if rounded else DrawUtil.rounded_rect(r, 0.0, 1)
		cv.draw_colored_polygon(pts, Palette.ACCENT)
		# Soft light behind the guest, and a few wallpaper stripes like the inn rooms.
		for k in 6:
			var x := s * (0.08 + k * 0.17)
			cv.draw_rect(Rect2(x, 0, s * 0.07, s), Color(1, 1, 1, 0.035))
		cv.draw_circle(Vector2(s * 0.5, s * 0.56), s * 0.36, Color(1, 1, 1, 0.08))
		cv.draw_circle(Vector2(s * 0.5, s * 0.56), s * 0.28, Color(1, 1, 1, 0.07)))
	cv.queue_redraw()


## The guest (Inspector Hunch, the detective) with a "?" thought bubble.
func _icon(cv: Control, s: float, with_bg: bool, with_guest: bool, scale := 1.0) -> void:
	if with_bg:
		_background(cv, s, true)
	var g := s * 0.62 * scale
	var center := Vector2(s * 0.5, s * 0.5)
	if with_guest:
		var a := GuestAvatar.new()
		a.setup({"id": "hunch"})
		a.mood = GuestAvatar.Mood.HAPPY
		a.size = Vector2(g, g)
		a.position = center - Vector2(g * 0.56, g * 0.40)
		cv.add_child(a)
	var bubble := Control.new()
	bubble.size = Vector2(s, s)
	cv.add_child(bubble)
	bubble.draw.connect(func():
		var bc := center + Vector2(g * 0.45, -g * 0.37)
		var br := g * 0.2
		bubble.draw_circle(center + Vector2(g * 0.37, -g * 0.1), br * 0.15, Color.WHITE)
		bubble.draw_circle(center + Vector2(g * 0.42, -g * 0.19), br * 0.24, Color.WHITE)
		DrawUtil.shape(bubble, DrawUtil.ellipse(bc, br * 1.08, br, 0.0, 40), Color.WHITE, Palette.INK, maxf(2.0, g * 0.018))
		var font: Font = UiTheme.title_font
		var fs := int(br * 1.5)
		var tw := font.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		bubble.draw_string(font, bc + Vector2(-tw / 2.0, fs * 0.36), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Palette.ACCENT))
	bubble.queue_redraw()


## Android 13 themed icons: one flat color, the system tints it.
func _mono(cv: Control, s: float) -> void:
	cv.draw.connect(func():
		var c := Vector2(s * 0.46, s * 0.54)
		var body := DrawUtil.squircle(c, s * 0.16, s * 0.14)
		cv.draw_colored_polygon(body, Color.WHITE)
		for dx in [-0.055, 0.055]:   # eyes: drawn black, cut out afterwards
			cv.draw_circle(c + Vector2(s * dx, -s * 0.01), s * 0.022, Color.BLACK)
		var bc := c + Vector2(s * 0.16, -s * 0.15)
		cv.draw_colored_polygon(DrawUtil.ellipse(bc, s * 0.085, s * 0.075), Color.WHITE)
		var font: Font = UiTheme.title_font
		var fs := int(s * 0.12)
		var tw := font.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		cv.draw_string(font, bc + Vector2(-tw / 2.0, fs * 0.36), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 1)))
	cv.queue_redraw()


## Play Store feature graphic: the title over a row of guests (re-render once the name is chosen).
func _feature(cv: Control) -> void:
	cv.draw.connect(func():
		cv.draw_rect(Rect2(0, 0, 1024, 500), Palette.ACCENT)
		for k in 15:
			cv.draw_rect(Rect2(k * 70.0, 0, 35, 500), Color(1, 1, 1, 0.035))
		cv.draw_rect(Rect2(0, 380, 1024, 120), Color(Palette.ACCENT_DARK, 0.9))
		cv.draw_rect(Rect2(0, 376, 1024, 8), Color(1, 1, 1, 0.12)))
	cv.queue_redraw()
	var title := Label.new()
	title.text = Branding.GAME_TITLE
	title.add_theme_font_override("font", UiTheme.title_font)
	title.add_theme_font_size_override("font_size", 110)
	title.add_theme_color_override("font_color", Color.WHITE)
	title.add_theme_constant_override("outline_size", 18)
	title.add_theme_color_override("font_outline_color", Palette.ACCENT_DARK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size = Vector2(1024, 140)
	title.position = Vector2(0, 40)
	cv.add_child(title)
	var sub := Label.new()
	sub.text = "Cozy logic puzzles at the inn"
	sub.add_theme_font_size_override("font_size", 40)
	sub.add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.size = Vector2(1024, 60)
	sub.position = Vector2(0, 170)
	cv.add_child(sub)
	var ids := ["barnacle", "duchess", "smokey", "hunch", "count", "chilly", "bob"]
	for k in ids.size():
		var a := GuestAvatar.new()
		a.setup({"id": ids[k]})
		a.mood = GuestAvatar.Mood.HAPPY if k % 2 == 0 else GuestAvatar.Mood.NEUTRAL
		a.size = Vector2(150, 150)
		a.position = Vector2(42 + k * 136, 262 + (12 if k % 2 else 0))
		cv.add_child(a)


func _splash(cv: Control, s: float) -> void:
	_icon(cv, s * 0.62, false, true)
	var title := Label.new()
	title.text = Branding.GAME_TITLE
	title.add_theme_font_override("font", UiTheme.title_font)
	title.add_theme_font_size_override("font_size", 104)
	title.add_theme_color_override("font_color", Palette.INK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size = Vector2(s, 140)
	title.position = Vector2(0, s * 0.64)
	cv.add_child(title)
	# Center the guest block above the title.
	for c in cv.get_children():
		if c != title:
			c.position.x += s * 0.19
			c.position.y += s * 0.02
