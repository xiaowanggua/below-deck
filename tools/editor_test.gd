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


func _key(code: Key, ctrl := false, shift := false) -> void:
	for pressed in [true, false]:
		var k := InputEventKey.new()
		k.keycode = code
		k.physical_keycode = code
		k.pressed = pressed
		k.ctrl_pressed = ctrl
		k.meta_pressed = false
		k.shift_pressed = shift
		Input.parse_input_event(k)
		await _frames(2)


func _cell_screen(e: MapEditor, l: int, c: Vector2i) -> Vector2:
	return e.vp_container.get_global_rect().position + e.rig.unproject(e.preview.grid.center(l, c))


## Tools driven through real input in the 2D view.
func _more_tools(e: MapEditor) -> void:
	e.vp_container.grab_focus()
	e.set_layer(1)
	await _key(KEY_TAB)
	_check("Tab switches to 2D", e.view_mode == "2d")
	e.rig.target = e.preview.grid.center(1, Vector2i(8, 22))
	e.rig.ortho_size = 22.0
	e.rig.set_mode(e.view_mode)
	await _frames(5)
	# paint a two-cell office in the solid row south of the corridor
	e.set_tool("paint")
	var pt: EdTool = e.tools.paint
	pt.set("brush", 0)
	pt.set("room_type", "office")
	var rooms0 := (e.doc.zone().rooms as Dictionary).size()
	await _drag(_cell_screen(e, 1, Vector2i(9, 24)), _cell_screen(e, 1, Vector2i(10, 24)))
	await _frames(5)
	_check("paint tool makes a room", (e.doc.zone().rooms as Dictionary).size() == rooms0 + 1)
	await _shot("12_painted_2d")
	await _key(KEY_Z, true)
	await _frames(5)
	_check("Ctrl+Z undoes the paint", (e.doc.zone().rooms as Dictionary).size() == rooms0)
	# paint a crawl duct run along the drag path
	pt.set("brush", 6)
	await _drag(_cell_screen(e, 1, Vector2i(9, 24)), _cell_screen(e, 1, Vector2i(12, 24)))
	await _frames(5)
	var dm: Array = e.doc.zone().layers[1].map
	var run_ok := true
	for x in range(9, 13):
		run_ok = run_ok and (dm[24] as String)[x] == "v"
	_check("duct brush paints a run", run_ok, str(dm[24]))
	e.doc.undo()
	await _frames(3)
	pt.set("brush", 0)
	# draw a pipe along the corridor
	e.set_tool("path")
	var path: EdTool = e.tools.path
	path.set("kind", 0)
	var n0 := (e.doc.zone().items as Array).size()
	for c: Vector2i in [Vector2i(2, 23), Vector2i(8, 23), Vector2i(8, 24)]:
		await _click(_cell_screen(e, 1, c))
	await _key(KEY_ENTER)
	await _frames(5)
	var last: Dictionary = (e.doc.zone().items as Array)[-1]
	_check("path tool draws a pipe", (e.doc.zone().items as Array).size() == n0 + 1 and last.type == "pipe_run" and (last.p.pts as Array).size() == 3, str(last.get("p", {}).get("pts", [])))
	e.doc.undo()
	# scatter barrels on the hold floor
	e.set_layer(0)
	e.rig.target = e.preview.grid.center(0, Vector2i(7, 9))
	e.rig.set_mode(e.view_mode)
	await _frames(5)
	e.set_tool("scatter")
	var sc: EdTool = e.tools.scatter
	sc.set("type", "barrel")
	sc.set("count", 4)
	n0 = (e.doc.zone().items as Array).size()
	await _click(_cell_screen(e, 0, Vector2i(7, 9)))
	await _frames(5)
	_check("scatter throws items", (e.doc.zone().items as Array).size() > n0, "+%d" % ((e.doc.zone().items as Array).size() - n0))
	e.doc.undo()
	# array copy of one barrel
	e.set_tool("select")
	var barrel := {}
	for it: Dictionary in e.doc.zone().items:
		if it.type == "barrel" and int(it.layer) == 0:
			barrel = it
	e.select([EdObj.ref("item", barrel.id)])
	e.set_tool("array")
	var ar: EdTool = e.tools.array
	ar.set("count", 4)
	ar.set("dx", 0.7)
	n0 = (e.doc.zone().items as Array).size()
	ar.call("_apply")
	await _frames(5)
	_check("array copies", (e.doc.zone().items as Array).size() == n0 + 3)
	e.doc.undo()
	# jitter: small nudges, one undo step
	var jit := []
	var before_j := {}
	for itj: Dictionary in e.doc.zone().items:
		if itj.type in ["barrel", "pallet"] and int(itj.layer) == 0 and jit.size() < 4:
			jit.append(EdObj.ref("item", itj.id))
			before_j[itj.id] = itj.pos
	e.select(jit)
	e.jitter_selection()
	await _frames(3)
	var moved_n := 0
	var within := true
	for rj: Dictionary in jit:
		var dpos: Vector3 = (e.doc.find_item(rj.id).pos as Vector3) - (before_j[rj.id] as Vector3)
		if dpos.length() > 0.001:
			moved_n += 1
		within = within and absf(dpos.x) <= 0.081 and absf(dpos.z) <= 0.081 and is_zero_approx(dpos.y)
	_check("jitter nudges a little", moved_n == jit.size() and within, "%d/%d moved" % [moved_n, jit.size()])
	e.doc.undo()
	_check("jitter undoes in one step", ((e.doc.find_item(jit[0].id).pos as Vector3) - (before_j[jit[0].id] as Vector3)).length() < 0.001)
	# rotate by dragging round the selection
	e.set_tool("rotate")
	e.select([EdObj.ref("item", barrel.id)])
	var yaw0 := float(e.doc.find_item(barrel.id).get("yaw", 0.0))
	var c0 := e.vp_container.get_global_rect().position + e.rig.unproject(barrel.pos)
	await _drag(c0 + Vector2(60, 0), c0 + Vector2(0, 60))
	await _frames(5)
	_check("rotate tool turns", absf(float(e.doc.find_item(barrel.id).get("yaw", 0.0)) - yaw0) > 10.0)
	e.doc.undo()
	e.set_tool("select")
	# Delete key and undo
	e.select([EdObj.ref("item", barrel.id)])
	await _key(KEY_DELETE)
	_check("Delete removes", e.doc.find_item(barrel.id).is_empty())
	await _key(KEY_Z, true)
	_check("undo brings it back", not e.doc.find_item(barrel.id).is_empty())
	# prefabs: save two items, place them, clean up
	var two := []
	for it2: Dictionary in e.doc.zone().items:
		if it2.type == "barrel" and int(it2.layer) == 0 and two.size() < 2:
			two.append(EdObj.ref("item", it2.id))
	e.select(two)
	var file: String = e.prefabs.save_selection("测试组合")
	_check("prefab saved", FileAccess.file_exists(PrefabLib.DIR.path_join(file)), file)
	var data: Dictionary = MapIO.load_json(PrefabLib.DIR.path_join(file))
	n0 = (e.doc.zone().items as Array).size()
	e.doc.edit("test prefab", {items_all = true}, func() -> void: e.prefabs.place(data, e.preview.grid.center(0, Vector2i(5, 5)), 90.0, 0))
	_check("prefab placed", (e.doc.zone().items as Array).size() == n0 + 2)
	e.doc.undo()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PrefabLib.DIR.path_join(file)))
	# play-test export
	var tmp := "user://editor_test_export"
	e.doc.export_to(tmp)
	_check("play-test export", FileAccess.file_exists(tmp.path_join("zones/hold.json")) and FileAccess.file_exists(tmp.path_join("ship.json")))
	# zone settings dialog opens
	e.open_zone_settings()
	await _frames(5)
	var dlg := e.find_children("*", "AcceptDialog", true, false)
	_check("zone settings opens", not dlg.is_empty())
	await _shot("13_zone_settings")
	for d in dlg:
		d.queue_free()
	await _key(KEY_TAB)
	_check("Tab back to 3D", e.view_mode == "3d")
	e.set_tool("select")


## Free camera and the game / edit rendering.
func _camera_tests(e: MapEditor) -> void:
	_check("3D opens in game rendering", e.render["3d"] == "game" and e.preview.game_light and e.preview.cut == "full")
	_check("grid is off by default", not e.show_grid)
	var mid := e.vp_container.get_global_rect().get_center()
	var m := InputEventMouseMotion.new()
	m.position = mid
	m.global_position = mid
	Input.parse_input_event(m)
	await _frames(2)
	# W flies forward on the level
	var e0: Vector3 = e.rig.eye
	await _hold(KEY_W, 20)
	var d: Vector3 = e.rig.eye - e0
	_check("W flies forward", Vector2(d.x, d.z).length() > 0.5 and absf(d.y) < 0.01, "moved %s" % d)
	# E climbs
	e0 = e.rig.eye
	await _hold(KEY_E, 12)
	_check("E climbs", e.rig.eye.y - e0.y > 0.3, "dy %.2f" % (e.rig.eye.y - e0.y))
	# not while typing: a focused text box keeps the keys
	var le := LineEdit.new()
	e.add_child(le)
	le.grab_focus()
	await _frames(2)
	e0 = e.rig.eye
	await _hold(KEY_W, 10)
	_check("typing does not fly", e.rig.eye.distance_to(e0) < 0.01)
	le.queue_free()
	e.vp_container.grab_focus()
	# right-drag looks around
	var y0: float = e.rig.yaw
	var b := InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_RIGHT
	b.pressed = true
	b.position = mid - e.vp_container.get_global_rect().position
	b.global_position = mid
	Input.parse_input_event(b)
	await _frames(2)
	for i in 5:
		var mm := InputEventMouseMotion.new()
		mm.position = mid
		mm.global_position = mid
		mm.relative = Vector2(20, 0)
		mm.button_mask = MOUSE_BUTTON_MASK_RIGHT
		Input.parse_input_event(mm)
		await _frames(1)
	# the wheel while looking sets the flying speed
	var s0: float = e.rig.speed
	var wh := InputEventMouseButton.new()
	wh.button_index = MOUSE_BUTTON_WHEEL_UP
	wh.pressed = true
	wh.position = b.position
	wh.global_position = mid
	wh.button_mask = MOUSE_BUTTON_MASK_RIGHT
	Input.parse_input_event(wh)
	await _frames(2)
	b = b.duplicate()
	b.pressed = false
	Input.parse_input_event(b)
	await _frames(3)
	_check("right-drag looks around", absf(wrapf(e.rig.yaw - y0, -180, 180)) > 10.0, "yaw %.1f -> %.1f" % [y0, e.rig.yaw])
	_check("wheel while looking sets speed", e.rig.speed > s0, "%.1f -> %.1f" % [s0, e.rig.speed])
	_check("mouse released after looking", Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	await _shot("01b_flown")
	# Z: edit lighting with the cutaway, and back
	await _key(KEY_Z)
	await _frames(5)
	_check("Z switches to edit lighting", not e.preview.game_light and e.preview.cut == "half")
	await _shot("01c_edit_light")
	await _key(KEY_Z)
	await _frames(5)
	_check("Z back to game rendering", e.preview.game_light and e.preview.cut == "full")
	await _key(KEY_G)
	_check("G toggles the grid", e.show_grid)
	await _key(KEY_G)
	# back to the spawn view for the rest of the test
	e.switch_zone(0)
	await _frames(20)


## The agent bridge, called in-process (the HTTP side is exercised by tools/agent/editor_bridge.py).
func _agent_tests(e: MapEditor) -> void:
	if e.agent == null or not e.agent.is_running():
		_check("agent bridge running", false)
		return
	_check("agent bridge running", FileAccess.file_exists("res://.godot/agent_bridge.json"), "port %d" % e.agent.port)
	var st: Dictionary = await e.agent.call_command("status", {})
	_check("agent status", st.ok and st.result.has("zone"))
	var n0 := (e.doc.zone().items as Array).size()
	var ex: Dictionary = await e.agent.call_command("exec", {code = "var id := api.add_item(\"barrel\", [0.0, -9.0, -75.0], 0.0, 0)\napi.log(id)\nreturn id", label = "agent test"})
	_check("agent exec places an item", ex.ok and String(ex.result.result) != "" and (e.doc.zone().items as Array).size() == n0 + 1, str(ex))
	_check("agent exec is one undo step", e.doc.undo_stack[-1].label == "agent test")
	var bad: Dictionary = await e.agent.call_command("exec", {code = "api.add_item(\"barrel\", [1.0, -9.0, -75.0])\nvar x = null\nx.oops()"})
	_check("agent exec rolls back on error", bad.ok and bool(bad.result.rolled_back) and (e.doc.zone().items as Array).size() == n0 + 1)
	var sh: Dictionary = await e.agent.call_command("screenshot", {focus = "item:" + String(ex.result.result), max_width = 480})
	_check("agent screenshot", sh.ok and FileAccess.file_exists(String(sh.result.path)), str(sh.get("result", {})))
	var h: Dictionary = await e.agent.call_command("history", {undo = 1})
	_check("agent undo", h.ok and (e.doc.zone().items as Array).size() == n0)
	var f: Dictionary = await e.agent.call_command("find", {kind = "door"})
	_check("agent find", f.ok and (f.result as Array).size() == (e.doc.zone().doors as Array).size())
	var c: Dictionary = await e.agent.call_command("catalog", {text = "shelf"})
	_check("agent catalog", c.ok and not (c.result as Array).is_empty())
	# paint through the agent grows the map too
	var rows_b := (e.doc.zone().layers[1].map as Array).size()
	var pr: Dictionary = await e.agent.call_command("paint", {layer = 1, brush = "C", rect = [2, rows_b + 1, 3, rows_b + 1]})
	_check("agent paint grows the map", pr.ok and (e.doc.zone().layers[1].map as Array).size() == rows_b + 2, str(pr.get("result", {})))
	e.doc.undo()
	await _frames(3)
	# update coerces arrays into Godot values (off was stored as an Array before)
	var up: Dictionary = await e.agent.call_command("update", {ref = "spawn", set = {off = [0, 0]}})
	_check("agent update coerces off", up.ok and (e.doc.zone().spawn.off is Vector2), str(up.get("result", {})))
	e.doc.undo()
	# placing fixtures and crew
	var n_crew0 := (e.doc.zone().crew as Array).size()
	var pc: Dictionary = await e.agent.call_command("place", {kind = "crew", layer = 0, cell = [2, 5], model = "deckhand", role = "guard", stats = {hp = 120}})
	var crew_ok: bool = pc.ok and (e.doc.zone().crew as Array).size() == n_crew0 + 1
	if crew_ok:
		var nc: Dictionary = (e.doc.zone().crew as Array)[-1]
		crew_ok = String(nc.get("role", "")) == "guard" and float((nc.get("stats", {}) as Dictionary).get("hp", 0.0)) == 120.0
	_check("agent place crew", crew_ok, str(pc.get("result", {})))
	e.doc.undo()
	# a door on a room's corridor wall
	var door_cell := Vector2i(-1, -1)
	var door_dir := Vector2i.ZERO
	var zm: Array = e.doc.zone().layers[1].map
	for j in zm.size():
		for i in (zm[j] as String).length():
			var t := (zm[j] as String)[i]
			if not ShipLayout.is_room(t):
				continue
			for d: Vector2i in ShipLayout.DIRS:
				var n2 := Vector2i(i, j) + d
				if n2.y < zm.size() and n2.x < (zm[n2.y] as String).length() and ZoneDefs.walkable((zm[n2.y] as String)[n2.x]) and not ShipLayout.is_room((zm[n2.y] as String)[n2.x]):
					door_cell = Vector2i(i, j)
					door_dir = d
					break
			if door_cell.x >= 0:
				break
		if door_cell.x >= 0:
			break
	var n_door0 := (e.doc.zone().doors as Array).size()
	var pd: Dictionary = await e.agent.call_command("place", {kind = "door", layer = 1, cell = door_cell, dir = door_dir, style = "watertight", needs_hands = true})
	_check("agent place door", pd.ok and (e.doc.zone().doors as Array).size() == n_door0 + 1 and String((e.doc.zone().doors as Array)[-1].get("style", "")) == "watertight", "cell %s dir %s: %s (doors %d -> %d)" % [door_cell, door_dir, str(pd), n_door0, (e.doc.zone().doors as Array).size()])
	e.doc.undo()
	# duct mouth direction
	var mouth_key := ""
	for k2: String in e.doc.zone().get("mouths", {}):
		if int(k2.get_slice(",", 0)) == 0:
			mouth_key = k2
			break
	if mouth_key != "":
		var mc := Vector2i(int(mouth_key.get_slice(",", 1)), int(mouth_key.get_slice(",", 2)))
		var pm: Dictionary = await e.agent.call_command("mouth", {layer = 0, cell = mc, dir = [0, 1]})
		_check("agent mouth direction", pm.ok and (e.doc.zone().mouths[mouth_key] as Vector2i) == Vector2i(0, 1))
		e.doc.undo()
	# current view context: camera, focus point, selection and an inline screenshot
	e.set_layer(0)
	await _frames(5)
	var cx: Dictionary = await e.agent.call_command("context", {shot = true, max_width = 320})
	var shot: Dictionary = cx.result.get("shot", {}) if cx.ok else {}
	_check("agent context has camera / focus / shot", cx.ok and cx.result.has("camera") and cx.result.has("focus") and String(shot.get("png_base64", "")) != "",
		"focus=%s" % str(cx.result.get("focus", {})))
	# scatter around a known floor point (the same command an agent uses for "here, a few barrels")
	e.set_layer(0)
	var centre: Vector3 = e.preview.grid.center(0, Vector2i(3, 5))
	var n_b0 := (e.doc.zone().items as Array).size()
	var sc: Dictionary = await e.agent.call_command("scatter", {type = "barrel", around = [centre.x, centre.y, centre.z], count = 3, radius = 1.0})
	_check("agent scatter places barrels", sc.ok and (e.doc.zone().items as Array).size() == n_b0 + 3, str(sc.get("result", {})))
	e.doc.undo()
	await _frames(3)
	# live reload: a script written to disk shows up without restarting
	var live_path := "res://scripts/map/items/cargo/live_test_item.gd"
	var lf := FileAccess.open(live_path, FileAccess.WRITE)
	if lf:
		lf.store_string("@tool\nextends ItemType\n\nfunc _init():\n\tid = \"live_test_item\"\n\tname = \"测试\"\n\tcat = \"货物\"\n\tmount = \"floor\"\n\tbox = [0.2, 0.2, 0.2]\n")
		lf.close()
	if e.live:
		e.live.check(true)
	_check("live reload picks up a new item script", ItemTypes.get_type("live_test_item") != null)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(live_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(live_path + ".uid"))
	if e.live:
		e.live.check(true)
	_check("live reload drops a deleted item script", ItemTypes.get_type("live_test_item") == null)
	var u: Dictionary = await e.agent.call_command("nope", {})
	_check("agent unknown command", not u.ok)


## The X / Y / Z move arrows: hover and drag along one axis.
func _gizmo_tests(e: MapEditor) -> void:
	e.set_tool("select")
	var r: Dictionary = e.selection[0]
	var a0: Vector3 = e.ops.anchor_of(r)
	var origin := e.vp_container.get_global_rect().position
	var x0: Vector3 = e.doc.get_obj(r).pos
	var sx: Dictionary = e.axis_segment("x", a0)
	var mx: Vector2 = (sx.a as Vector2).lerp(sx.b, 0.65)
	var m := InputEventMouseMotion.new()
	m.position = origin + mx
	m.global_position = origin + mx
	Input.parse_input_event(m)
	await _frames(3)
	_check("move gizmo hover", e.axis_hover == "x", "hover=%s" % e.axis_hover)
	var dx := ((sx.b as Vector2) - (sx.a as Vector2)).normalized()
	await _drag(origin + mx, origin + mx + dx * 90.0)
	await _frames(4)
	var p1: Vector3 = e.doc.get_obj(r).pos
	_check("X arrow moves on X only", absf(p1.x - x0.x) > 0.1 and absf(p1.y - x0.y) < 0.02 and absf(p1.z - x0.z) < 0.02, "%s -> %s" % [x0, p1])
	e.doc.undo()
	await _frames(3)
	var sy: Dictionary = e.axis_segment("y", a0)
	var my: Vector2 = (sy.a as Vector2).lerp(sy.b, 0.65)
	var dy := ((sy.b as Vector2) - (sy.a as Vector2)).normalized()
	await _drag(origin + my, origin + my + dy * 70.0)
	await _frames(4)
	var p2: Vector3 = e.doc.get_obj(r).pos
	_check("Y arrow moves on Y only", absf(p2.y - x0.y) > 0.1 and absf(p2.x - x0.x) < 0.02 and absf(p2.z - x0.z) < 0.02, "%s -> %s" % [x0, p2])
	await _shot("11b_gizmo")
	e.doc.undo()
	await _frames(3)
	var room_key := ""
	for k2: String in e.doc.zone().rooms:
		room_key = k2
		break
	if room_key != "":
		e.select([EdObj.ref("room", room_key)])
		_check("no move gizmo on rooms", e.gizmo_anchor() == null)
		e.select([r])
		await _frames(2)


## Drag with Shift held: moves the selection vertically instead of along the floor.
func _shift_drag(a: Vector2, b2: Vector2) -> void:
	var sk := InputEventKey.new()
	sk.keycode = KEY_SHIFT
	sk.physical_keycode = KEY_SHIFT
	sk.pressed = true
	Input.parse_input_event(sk)
	await _frames(2)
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
	b.shift_pressed = true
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
	var su := sk.duplicate()
	su.pressed = false
	Input.parse_input_event(su)
	await _frames(3)


func _hold(code: Key, frames: int) -> void:
	# keep the pointer over the view so the camera takes the keys
	var e := get_tree().current_scene as MapEditor
	var mid := e.vp_container.get_global_rect().get_center()
	var mm0 := InputEventMouseMotion.new()
	mm0.position = mid - e.vp_container.get_global_rect().position
	mm0.global_position = mid
	Input.parse_input_event(mm0)
	await _frames(2)
	var k := InputEventKey.new()
	k.keycode = code
	k.physical_keycode = code
	k.pressed = true
	Input.parse_input_event(k)
	await _frames(frames)
	var u := k.duplicate()
	u.pressed = false
	Input.parse_input_event(u)
	for i in 120:                # let the camera coast to a stop
		await _frames(1)
		if not (get_tree().current_scene as MapEditor).rig.is_flying():
			break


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
	await _camera_tests(e)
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
	_check("undo restores", ((back.pos as Vector3) - p0).length() < 0.01 and is_equal_approx(float(ItemTypes.params_of(back).w), w0),
		"pos %s / %s  w %.2f / %.2f  history %s" % [back.pos, p0, float(ItemTypes.params_of(back).w), w0, e.doc.undo_stack.map(func(u: Dictionary) -> String: return u.label)])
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
		e.preview_patrol(crew.id)
		await _frames(30)
		_check("patrol preview walks", not (e.get("_patrol_preview") as Dictionary).is_empty() and float(e.get("_patrol_preview").t) > 0.1)
		e.preview_patrol(crew.id)
		_check("patrol preview stops", (e.get("_patrol_preview") as Dictionary).is_empty())
	# ducts: picked through the wall in 3D, and a mouth's direction can be set
	e.set_layer(0)
	await _frames(5)
	var mo: Dictionary = {}
	for m2: Dictionary in e.preview.lay.mouths:
		if int(m2.l) == 0:
			mo = m2
			break
	var n3: Vector3 = mo.n
	var mp: Vector3 = mo.pos
	e.rig.eye = mp + n3 * 1.8 + Vector3(0, 1.4, 0)      # stay in the alley along the wall (containers beyond)
	e.rig.yaw = rad_to_deg(atan2(n3.x, n3.z))
	e.rig.pitch = -20.0
	e.rig.set_mode("3d")
	await _frames(10)
	var behind := e.preview.grid.center(0, mo.c)
	var hit: Dictionary = e.picker.pick(e.rig.unproject(Vector3(behind.x, e.preview.grid.layer_y(0) + 0.3, behind.z) - n3 * 0.2))
	var want := "0,%d,%d" % [(mo.c as Vector2i).x, (mo.c as Vector2i).y]
	_check("duct picked through the wall", not hit.is_empty() and hit.ref.k == "cell" and hit.ref.id == want, str(hit.get("ref", {})))
	e.select([EdObj.ref("cell", want)])
	await _frames(5)
	await _shot("08c_duct")
	var flip := -(mo.dir as Vector2i)
	e.doc.edit("test mouth", {structure = true}, func() -> void:
		var mm: Dictionary = e.doc.zone().get("mouths", {})
		mm[want] = flip
		e.doc.zone().mouths = mm)
	await _frames(5)
	_check("mouth direction is editable", e.preview.lay._mouth_dir(0, mo.c) == flip)
	e.doc.undo()
	await _frames(5)
	e.set_layer(1)
	# console links: tick a door, it is in the console's list; deleting the door drops it
	var dz: Dictionary = e.doc.zone()
	if dz.get("console") is Dictionary and not (dz.get("doors", []) as Array).is_empty():
		var did: String = (dz.doors as Array)[0].id
		_check("console opens the next zone by default", ZoneDefs.console_targets(dz).has("next_entry"))
		e.select([EdObj.ref("console", "console")])
		await _frames(5)
		e.doc.edit("test link", {meta = true}, func() -> void:
			var cur := ZoneDefs.console_targets(e.doc.zone())
			cur.append(did)
			e.doc.zone().console.opens = cur)
		_check("door linked to the console", ZoneDefs.console_targets(e.doc.zone()).has(did))
		await _shot("08d_console_links")
		e.doc.edit("test delete door", {structure = true}, func() -> void: e.ops.delete([EdObj.ref("door", did)]))
		_check("deleting a door unlinks it", not ZoneDefs.console_targets(e.doc.zone()).has(did))
		e.doc.undo()
		e.doc.undo()
		await _frames(5)
		_check("links undo", not e.doc.zone().console.has("opens"))
	# painting past the end of the map grows it; painting before row 0 shifts the map, not the world
	var l1 := 1
	var rows0 := (e.doc.zone().layers[l1].map as Array).size()
	var ext: Dictionary = {}
	e.doc.begin("extend test")
	ext = e.ops.extend_grid([Vector2i(2, rows0 + 1), Vector2i(3, rows0 + 1)])
	e.ops.fill_cells(l1, ext.cells, "C")
	e.doc.commit({structure = true})
	var grown: Array = e.doc.zone().layers[l1].map
	_check("painting beyond the map grows it", grown.size() == rows0 + 2 and (grown[rows0 + 1] as String)[2] == "C",
		"rows %d -> %d" % [rows0, grown.size()])
	await _frames(5)
	e.doc.undo()
	await _frames(3)
	_check("growing the map undoes", (e.doc.zone().layers[l1].map as Array).size() == rows0)
	var dref := EdObj.ref("door", (e.doc.zone().doors as Array)[0].id)
	var before_pos: Vector3 = EdObj.xform(e.doc, dref).origin
	var row00: int = int(e.doc.zone().row0)
	e.doc.begin("prepend test")
	ext = e.ops.extend_grid([Vector2i(2, -2)])
	e.doc.commit({structure = true})
	await _frames(5)
	var after_pos: Vector3 = EdObj.xform(e.doc, dref).origin
	_check("prepending rows keeps the world in place", int(e.doc.zone().row0) == row00 - 2 and before_pos.distance_to(after_pos) < 0.01,
		"row0 %d -> %d, moved %.2f" % [row00, int(e.doc.zone().row0), before_pos.distance_to(after_pos)])
	e.doc.undo()
	await _frames(3)
	_check("prepending undoes", int(e.doc.zone().row0) == row00)
	# crew: the old gate flag is a free role now; a door's look, state and behaviour are fields
	e.doc.edit("role test", {crew = true}, func() -> void: (e.doc.zone().crew as Array)[0].role = "guard")
	_check("crew role is data", String((e.doc.zone().crew as Array)[0].get("role", "")) == "guard")
	e.doc.undo()
	e.doc.edit("door style test", {structure = true}, func() -> void:
		(e.doc.zone().doors as Array)[0].style = "watertight"
		(e.doc.zone().doors as Array)[0].state = "locked")
	await _frames(3)
	_check("door style/state are fields", String(e.doc.zone().doors[0].get("style", "")) == "watertight" and String(e.doc.zone().doors[0].get("state", "")) == "locked")
	e.doc.undo()
	await _frames(3)
	# height: the snap toggle decides whether a ceiling item is pulled to the deckhead
	e.set_layer(0)
	var hbox := AABB(Vector3(-0.5, 0, -0.5), Vector3(1, 1, 1))
	e.snap.mount_on = true
	var rh: Dictionary = e.snap.item(Vector3(0, -9.0, -60), 0.0, hbox, 0, "ceiling", [])
	var top: float = e.preview.grid.layer_top(0)
	e.snap.mount_on = false
	var rf: Dictionary = e.snap.item(Vector3(0, -9.0, -60), 0.0, hbox, 0, "ceiling", [])
	e.snap.mount_on = true
	_check("height snap lifts ceiling items", absf(float(rh.pos.y) - (top - 0.02)) < 0.05, "y=%.2f top=%.2f" % [rh.pos.y, top])
	_check("height snap off keeps the height", absf(float(rf.pos.y) + 9.0) < 0.01, "y=%.2f" % rf.pos.y)
	# Shift+drag lifts a selected ceiling light
	var flu := {}
	for it2: Dictionary in e.doc.zone().items:
		if it2.type == "fluoro" and int(it2.layer) == 1:
			flu = it2
			break
	if not flu.is_empty():
		e.set_layer(1)
		e.select([EdObj.ref("item", flu.id)])
		e.focus_selection()
		await _frames(25)
		var y0: float = (flu.pos as Vector3).y
		var sp: Vector2 = e.vp_container.get_global_rect().position + e.rig.unproject((flu.pos as Vector3) + Vector3(0, -0.08, 0))
		await _shift_drag(sp, sp + Vector2(0, -90))
		await _frames(5)
		var y1: float = (e.doc.find_item(flu.id).pos as Vector3).y
		_check("Shift+drag changes height", absf(y1 - y0) > 0.3, "%.2f -> %.2f" % [y0, y1])
		e.doc.undo()
		await _frames(3)
		e.set_layer(0)
	# view toggles: one deck hidden by hand (direct, not depending on the current deck), light ranges
	e.set_layer(1)
	e.set_layer_visible(0, false)
	await _frames(5)
	var low_n := 0
	var low_vis := 0
	for it3: Dictionary in e.doc.zone().items:
		if int(it3.layer) == 0 and e.preview.item_nodes.has(it3.id):
			low_n += 1
			if (e.preview.item_nodes[it3.id] as Node3D).visible:
				low_vis += 1
	_check("lower deck can be hidden", not e.preview.is_layer_on(0) and low_vis == 0, "below=%d visible=%d" % [low_n, low_vis])
	e.set_layer_visible(0, true)
	await _frames(3)
	# per-deck visibility, with a 3-deck zone
	var bi := e.doc.ids.find("bridge")
	if bi >= 0:
		e.switch_zone(bi)
		await _frames(20)
		e.set_layer(0)
		await _frames(5)
		_check("bridge has three decks", e.preview.lay.L.size() == 3, "%d decks" % e.preview.lay.L.size())
		e.show_all_layers()
		await _frames(5)
		_check("all decks can be shown", e.preview.is_layer_on(0) and e.preview.is_layer_on(1) and e.preview.is_layer_on(2))
		e.set_layer_visible(2, false)
		await _frames(5)
		var top_hidden := true
		for it4: Dictionary in e.doc.zone().items:
			if int(it4.layer) == 2 and e.preview.item_nodes.has(it4.id):
				top_hidden = top_hidden and not (e.preview.item_nodes[it4.id] as Node3D).visible
		_check("one deck can be hidden", not e.preview.is_layer_on(2) and top_hidden)
		e.only_current_layer()
		await _frames(5)
		_check("only the current deck", e.preview.is_layer_on(0) and not e.preview.is_layer_on(1) and not e.preview.is_layer_on(2))
		e.show_all_layers()
		await _frames(5)
		e.switch_zone(0)
		await _frames(20)
	e.show_light_ranges = true
	e.redraw()
	await _frames(5)
	await _shot("08b_light_ranges")
	e.show_light_ranges = false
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
	await _gizmo_tests(e)
	await _more_tools(e)
	# other zones open
	for zi in e.doc.zones.size():
		e.switch_zone(zi)
		await _frames(10)
		_check("zone %s opens" % e.doc.ids[zi], e.preview.grid != null)
		e._validate()
		var errs := e.issues.filter(func(i: Dictionary) -> bool: return i.sev == "err")
		_check("zone %s has no map errors" % e.doc.ids[zi], errs.is_empty(), "" if errs.is_empty() else str(errs[0].msg))
	e.switch_zone(1)
	await _frames(30)
	e.focus_selection()
	await _frames(20)
	await _shot("09_engine")
	e.set_game_light(true)
	await _frames(30)
	await _shot("10_engine_game_light")
	e.set_game_light(false)
	await _agent_tests(e)
	print("editor test: %d/%d passed" % [_pass, _pass + _fail])
	get_tree().quit()
