extends Node3D
## Builds one of every item type (or one category) on a gallery floor, labels each with its id and
## saves a screenshot. Catches item scripts that error while building.
## godot --path . res://tools/item_gallery.tscn -- --cat=交互 --out=/tmp/gallery.png [--cols=6]

var out := "/tmp/item_gallery.png"
var cat := ""
var cols := 6
var only: Array = []          ## --ids=a,b: just these


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cat="):
			cat = a.trim_prefix("--cat=")
		elif a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--cols="):
			cols = int(a.trim_prefix("--cols="))
		elif a.begins_with("--ids="):
			only = a.trim_prefix("--ids=").split(",", false)
	_run.call_deferred()


func _run() -> void:
	ZoneDefs.ensure()
	ItemTypes.all()
	var ids := []
	for id: String in ItemTypes.ids():
		if (cat == "" or ItemTypes.get_type(id).cat == cat) and (only.is_empty() or only.has(id)):
			ids.append(id)
	var rows := ceili(ids.size() / float(cols))
	var gap := 2.9
	var b := ShipBuilder.new()
	b.async_build = false
	add_child(b)
	b.begin()
	var root := Node3D.new()
	root.name = "Gallery"
	add_child(root)
	b._set_roots(root)
	b.k.aabb(&"plates_dark", Vector3(-cols * gap * 0.5 - 1.5, -0.2, -rows * gap * 0.5 - 1.5), Vector3(cols * gap * 0.5 + 1.5, 0, rows * gap * 0.5 + 1.5), true)
	var legend := []
	for i in ids.size():
		var id: String = ids[i]
		var t := ItemTypes.get_type(id)
		var x := (i % cols - (cols - 1) * 0.5) * gap
		var z := (floori(float(i) / cols) - (rows - 1) * 0.5) * gap
		var y := 0.0
		match t.mount:
			"wall":
				b.k.aabb(&"wall_paint", Vector3(x - 1.1, 0, z - 0.36), Vector3(x + 1.1, 2.65, z - 0.3), true)
			"surface":
				b.k.aabb(&"wood", Vector3(x - 0.55, 0, z - 0.45), Vector3(x + 0.55, 0.9, z + 0.45), true)
				y = 0.9
			"ceiling":
				y = 2.7
		ItemTypes.build_type(b, id, Vector3(x, y, z))
		var lab := Label3D.new()
		lab.text = id
		lab.position = Vector3(x, 0.02, z + 1.05)
		lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lab.font_size = 40
		lab.pixel_size = 0.0035
		lab.outline_size = 8
		lab.modulate = Color(0.92, 0.9, 0.75)
		lab.no_depth_test = true
		add_child(lab)
		legend.append("%2d  %-18s %-8s %s" % [i, id, t.cat, t.name])
	b.k.flush("GalleryItems")
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.06, 0.07)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.76, 0.78)
	env.ambient_light_energy = 1.1
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 35, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 46.0
	cam.near = 0.05
	cam.far = 300.0
	add_child(cam)
	cam.current = true
	var dist := maxf(rows * gap * 0.62, cols * gap * 0.4) + 6.0
	cam.position = Vector3(0, dist * 0.85, dist)
	cam.look_at(Vector3(0, 0.9, 0))
	get_window().size = Vector2i(1800, 1100)
	for i in 30:
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png(out)
	var f := FileAccess.open(out.get_basename() + ".txt", FileAccess.WRITE)
	if f:
		f.store_string(("gallery %s (%d)\n" % [cat if cat != "" else "all", ids.size()]) + "\n".join(legend))
	print("gallery: %d items -> %s" % [ids.size(), out])
	get_tree().quit()
