extends SceneTree
## Tiles screenshots into contact sheets for quick visual review.
## Run: godot --headless --path game -s res://tools/contact_sheet.gd -- --dir=F:/x --cols=4 --w=360 --per=8


func _initialize() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var dir: String = args.get("dir", "")
	var cols := int(args.get("cols", "4"))
	var w := int(args.get("w", "360"))
	var per := int(args.get("per", "8"))
	var files := Array(DirAccess.get_files_at(dir)).filter(func(f): return f.ends_with(".png") and not f.begins_with("sheet"))
	files.sort()
	var sheet_no := 0
	var i := 0
	while i < files.size():
		var batch := files.slice(i, i + per)
		var imgs := []
		var h := 0
		for f in batch:
			var img := Image.load_from_file(dir + "/" + f)
			img.resize(w, int(img.get_height() * float(w) / img.get_width()), Image.INTERPOLATE_LANCZOS)
			h = maxi(h, img.get_height())
			imgs.append(img)
		var rows := ceili(float(imgs.size()) / cols)
		var out := Image.create(cols * w + (cols - 1) * 6, rows * h + (rows - 1) * 6, false, Image.FORMAT_RGB8)
		out.fill(Color.BLACK)
		for k in imgs.size():
			var img: Image = imgs[k]
			img.convert(Image.FORMAT_RGB8)
			out.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i((k % cols) * (w + 6), (k / cols) * (h + 6)))
		var path := "%s/sheet%02d.png" % [dir, sheet_no]
		out.save_png(path)
		print(path, " <- ", ", ".join(batch))
		sheet_no += 1
		i += per
	quit(0)
