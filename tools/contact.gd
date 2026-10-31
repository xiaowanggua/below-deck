extends SceneTree
## Contact sheet: godot --headless -s res://tools/contact.gd -- out.png cols w a.png b.png ...
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	var cols := int(args[1])
	var w := int(args[2])
	var files := args.slice(3)
	var h := int(w * 9.0 / 16.0)
	var rows := int(ceil(files.size() / float(cols)))
	var sheet := Image.create(cols * w, rows * h, false, Image.FORMAT_RGB8)
	for i in files.size():
		var img := Image.load_from_file(files[i])
		if img == null:
			continue
		img.convert(Image.FORMAT_RGB8)
		img.resize(w, h, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(img, Rect2i(0, 0, w, h), Vector2i((i % cols) * w, (i / cols) * h))
	sheet.save_png(out)
	quit()
