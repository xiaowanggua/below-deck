extends Node
## Map editor smoke test: opens the editor, selects, moves, resizes, stretches a room, paints a room,
## undoes, switches 2D / 3D and decks, runs the checks, and saves screenshots along the way.
## godot --path . res://scenes/map_editor.tscn -- --qa=res://tools/editor_test.gd [--out=/tmp/ed]

var out_dir := "/tmp/editor_shots"
var _pass := 0
var _fail := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _check(name: String, ok: bool, info := "") -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
	print("%s  %-36s %s" % ["PASS" if ok else "FAIL", name, info])


func _shot(name: String) -> void:
	await _frames(4)
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))


func _click(at: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = at
	m.global_position = at
	Input.parse_input_event(m)
	await _frames(2)
	for pressed in [true, false]:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT
		b.pressed = pressed
		b.position = at
		b.global_position = at
		Input.parse_input_event(b)
		await _frames(2)


func _drag(a: Vector2, b2: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = a
	m.global_position = a
	Input.parse_input_event(m)
	await _frames(2)
	var b := InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_LEFT
	b.pressed = true
	b.position = a
	b.global_position = a
	Input.parse_input_event(b)
	await _frames(2)
	for i in 10:
		var mm := InputEventMouseMotion.new()
		mm.position = a.lerp(b2, (i + 1) / 10.0)
		mm.global_position = mm.position
		mm.button_mask = MOUSE_BUTTON_MASK_LEFT
		mm.relative = (b2 - a) / 10.0
		Input.parse_input_event(mm)
		await _frames(1)
	var u := InputEventMouseButton.new()
	u.button_index = MOUSE_BUTTON_LEFT
	u.pressed = false
	u.position = b2
	u.global_position = b2
	Input.parse_input_event(u)
	await _frames(2)


func _run() -> void:
	var ed: Node = null
	for i in 600:
		ed = get_tree().current_scene
		if ed is MapEditor and (ed as MapEditor).preview and (ed as MapEditor).preview.grid:
			break
		await get_tree().process_frame
	_check("editor opened", ed is MapEditor)
	if not ed is MapEditor:
		get_tree().quit()
		return
	var e := ed as MapEditor
	get_window().size = Vector2i(1600, 900)
	await _frames(90)
	_check("zone built", e.preview.item_nodes.size() > 50, "items=%d" % e.preview.item_nodes.size())
	_check("crew built", e.preview.crew_nodes.size() > 0, "crew=%d" % e.preview.crew_nodes.size())
	await _shot("01_open")
	# select a shelf in the paint store and frame it
	var shelf := {}
	for it: Dictionary in e.doc.zone().items:
		if it.type == "shelf" and int(it.layer) == 1:
			shelf = it
			break
	_check("found a shelf", not shelf.is_empty())
	e.select([EdObj.ref("item", shelf.id)])
	e.focus_selection()
	await _frames(20)
	_check("shelf has handles", e.handles.size() >= 3, "handles=%d" % e.handles.size())
	await _shot("02_shelf")
	# resize through the doc like a handle drag would
	var w0: float = ItemTypes.params_of(shelf).w
	e.doc.edit("test resize", {items = [shelf.id]}, func() -> void:
		var p: Dictionary = (shelf.get("p", {}) as Dictionary).duplicate()
		p.w = w0 + 0.6
		shelf.p = p)
	await _frames(5)
	_check("resize rebuilt the item", e.preview.item_box(shelf.id).size.x > w0 + 0.4, "box=%s" % e.preview.item_box(shelf.id).size)
	# move it with snapping
	var p0: Vector3 = shelf.pos
	e.doc.begin("test move")
	var refs := [EdObj.ref("item", shelf.id)]
	var origs: Dictionary = e.ops.snapshot(refs)
	e.ops.move_group(refs, origs, refs[0], p0 + Vector3(1.0, 0, 0))
	e.doc.commit({items = [shelf.id]})
	_check("moved", ((shelf.pos as Vector3) - p0).length() > 0.9)
	e.doc.undo()
	e.doc.undo()
	await _frames(5)
	var back := e.doc.find_item(shelf.id)
	_check("undo restores", ((back.pos as Vector3) - p0).length() < 0.01 and is_equal_approx(float(ItemTypes.params_of(back).w), w0))
	# a room: select and stretch east by one cell
	var key := ""
	for k: String in e.doc.zone().rooms:
		if e.doc.zone().rooms[k].type == "paintstore":
			key = k
	e.select([EdObj.ref("room", key)])
	await _frames(5)
	_check("room handles", e.handles.size() == 4)
	await _shot("03_room")
	var l := int(key.get_slice(":", 0))
	var start_map: Array = (e.doc.zone().layers[l].map as Array).duplicate()
	var cells0 := EdObj.room_cells(e.doc, key).size()
	e.doc.begin("test stretch")
	var bb := EdObj.room_bounds(e.doc, key)
	var edge := roundi((bb.end.x + 0.12 - ZoneDefs.X0) / ZoneDefs.S) + 1
	e.ops.resize_room(key, "e", edge, start_map, e.ops.items_on_wall(key, "e"))
	e.doc.commit({structure = true, items_all = true})
	await _frames(5)
	var cells1 := EdObj.room_cells(e.doc, key).size()
	_check("room stretched", cells1 > cells0, "%d -> %d cells" % [cells0, cells1])
	await _shot("04_stretched")
	e.doc.undo()
	await _frames(5)
	_check("stretch undone", EdObj.room_cells(e.doc, key).size() == cells0)
	# paint a new room in the hold's solid row
	var paint: EdTool = e.tools.paint
	e.doc.begin("test paint")
	var letter: String = e.ops.free_letter(1)
	e.doc.zone().rooms["1:" + letter] = {type = "office"}
	e.ops.fill_cells(1, [Vector2i(9, 24), Vector2i(10, 24)], letter)
	e.doc.commit({structure = true})
	await _frames(5)
	_check("painted a room", EdObj.room_cells(e.doc, "1:" + letter).size() == 2)
	e.auto_furnish("1:" + letter)
	await _frames(5)
	_check("auto-furnished", e.selection.size() > 0, "items=%d" % e.selection.size())
	await _shot("05_new_room")
	e.doc.undo()
	e.doc.undo()
	await _frames(5)
	# 2D view
	e.select([])
	e.set_view_mode("2d")
	await _frames(20)
	await _shot("06_2d")
	e.set_layer(0)
	await _frames(20)
	await _shot("07_2d_l0")
	e.set_view_mode("3d")
	e.set_layer(1)
	# crew with cones and patrol
	var crew := {}
	for c: Dictionary in e.doc.zone().crew:
		if not (c.get("patrol", []) as Array).is_empty():
			crew = c
	if not crew.is_empty():
		e.select([EdObj.ref("crew", crew.id)])
		e.focus_selection()
		await _frames(20)
		_check("patrol handles", e.handles.size() == (crew.patrol as Array).size())
		await _shot("08_crew")
	# checks
	e._validate()
	_check("validation ran", e.issues is Array, "issues=%d" % e.issues.size())
	for i: Dictionary in e.issues.slice(0, 6):
		print("   issue: ", i.sev, " ", i.msg)
	# placing: a barrel through the place tool
	e.start_place({kind = "item", type = "barrel"})
	await _frames(5)
	var pt: EdTool = e.tools.place
	var n0 := (e.doc.zone().items as Array).size()
	pt.call("_update", e.vp.get_visible_rect().size * 0.5)
	if (pt.get("_at") as Dictionary).get("valid", false):
		pt.call("_place")
	_check("placed an item", (e.doc.zone().items as Array).size() == n0 + 1)
	e.set_tool("select")
	e.doc.undo()
	# real mouse input: click an item, drag it, drag a handle
	e.switch_zone(0)
	await _frames(20)
	var shelf2 := {}
	for it: Dictionary in e.doc.zone().items:
		if it.type == "shelf" and int(it.layer) == 1:
			shelf2 = it
			break
	e.select([EdObj.ref("item", shelf2.id)])
	e.focus_selection()
	e.select([])
	await _frames(15)
	var origin := e.vp_container.get_global_rect().position
	var sp: Vector2 = e.rig.unproject((shelf2.pos as Vector3) + Vector3(0, 1.0, 0))
	await _click(origin + sp)
	await _frames(5)
	_check("mouse click selects", e.selection.size() == 1 and e.selection[0].id == shelf2.id, str(e.selection))
	var before: Vector3 = shelf2.pos
	await _drag(origin + sp, origin + sp + Vector2(120, 0))
	await _frames(5)
	var moved: Dictionary = e.doc.find_item(shelf2.id)
	_check("mouse drag moves", ((moved.pos as Vector3) - before).length() > 0.3, "%s -> %s" % [before, moved.pos])
	e.doc.undo()
	await _frames(5)
	e.select([EdObj.ref("item", shelf2.id)])
	await _frames(5)
	var hx: Dictionary = {}
	for h: Dictionary in e.handles:
		if h.axis == "x" and float(h.sign) > 0:
			hx = h
	var hs: Vector2 = e.rig.unproject(hx.pos)
	var w_before: float = ItemTypes.params_of(e.doc.find_item(shelf2.id)).w
	await _drag(origin + hs, origin + hs + Vector2(160, 0))
	await _frames(5)
	var w_after: float = ItemTypes.params_of(e.doc.find_item(shelf2.id)).w
	_check("handle drag resizes", absf(w_after - w_before) > 0.15, "%.2f -> %.2f" % [w_before, w_after])
	await _shot("11_resized_by_mouse")
	e.doc.undo()
	# other zones open
	for zi in e.doc.zones.size():
		e.switch_zone(zi)
		await _frames(10)
		_check("zone %s opens" % e.doc.ids[zi], e.preview.grid != null)
	e.switch_zone(1)
	await _frames(30)
	e.focus_selection()
	await _frames(20)
	await _shot("09_engine")
	e.set_game_light(true)
	await _frames(30)
	await _shot("10_engine_game_light")
	e.set_game_light(false)
	print("editor test: %d/%d passed" % [_pass, _pass + _fail])
	get_tree().quit()
