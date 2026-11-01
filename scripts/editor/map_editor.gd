class_name MapEditor
extends Control
## The map editor: run scenes/map_editor.tscn (or the game with `-- --mapeditor`).
## Owns the open map (MapDoc), the 3D preview, camera, picking, snapping, tools and panels, and
## routes viewport input: camera navigation first, then the active tool.

const TOOL_DIR := "res://scripts/editor/tools"

var doc := MapDoc.new()
var preview: EditorPreview
var rig: CameraRig
var gizmo: EditorGizmo
var picker: EditorPicker
var snap: EditorSnap
var rel: EditorRelations
var ops: EdOps
var prefabs: PrefabLib
var thumbs: EdThumbs
var tools := {}
var tool: EdTool

var selection: Array = []
var handles: Array = []          ## [{pos, kind, ...}] yellow handles for the current selection
var readout := {}                ## {text, at} drag readout
var issues: Array = []
var view_mode := "3d"
var show_cones := true
var show_all_cones := false
var show_patrols := true
var show_labels := true
var show_grid := true               ## 2 m deck grid, and the snap-step grid round the cursor
var show_light_ranges := false      ## every light's footprint on the floor (selected lights always)
var _patrol_preview := {}           ## {id, t}: a dot walking the selected crew member's route

var title: TitleBar
var toolbar: ToolBar
var outliner: OutlinerPanel
var assets: AssetsPanel
var prefab_panel: PrefabsPanel
var inspector: InspectorPanel
var status: StatusBar
var drawer: DrawerPanel
var overlay: EditorOverlay
var vp_container: SubViewportContainer
var vp: SubViewport
var _side_stack: Control
var _toast: Label
var _toast_t := 0.0
var _dirty_draw := true
var _dirty_panels := false
var _validate_t := -1.0
var _rebuild_structure_t := -1.0
var _hover := {}
var _mouse := Vector2.ZERO        ## last pointer position over the viewport (from its events)


func _ready() -> void:
	Game.editor_mode = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_window().title = "深舱 · 地图编辑器"
	theme = EdTheme.make()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	doc.load_all()
	doc.zi = ZoneDefs.campaign[0] if not ZoneDefs.campaign.is_empty() else 0
	snap = EditorSnap.new(self)
	rel = EditorRelations.new(self)
	ops = EdOps.new(self)
	prefabs = PrefabLib.new(self)
	picker = EditorPicker.new(self)
	_load_tools()
	_build_ui()
	preview.setup(doc)
	thumbs.setup(preview)
	thumbs.ready_one.connect(func(k: String, t: Texture2D) -> void: assets.on_thumb(k, t))
	doc.changed.connect(_on_doc_changed)
	doc.zone_switched.connect(func(_i: int) -> void: _open_zone())
	doc.saved.connect(func(_i: int) -> void: title.refresh())
	set_tool("select")
	_open_zone()
	assets.build()
	prefab_panel.build()


func _load_tools() -> void:
	for f in DirAccess.get_files_at(TOOL_DIR):
		var file := f.trim_suffix(".remap").replace(".gdc", ".gd")
		if not file.ends_with(".gd"):
			continue
		var s: Script = load(TOOL_DIR.path_join(file))
		var t: Object = s.new() if s else null
		if t is EdTool and not tools.has((t as EdTool).id):
			(t as EdTool).ed = self
			tools[(t as EdTool).id] = t


func tool_list() -> Array:
	var out: Array = tools.values()
	out.sort_custom(func(a: EdTool, b: EdTool) -> bool: return a.order < b.order)
	return out


# ------------------------------------------------------------------ layout

func _build_ui() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 0)
	add_child(col)
	var bg := Panel.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.show_behind_parent = true
	add_child(bg)
	move_child(bg, 0)
	title = TitleBar.new(self)
	col.add_child(title)
	col.add_child(HSeparator.new())
	toolbar = ToolBar.new(self)
	col.add_child(toolbar)
	col.add_child(HSeparator.new())
	var split_l := HSplitContainer.new()
	split_l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(split_l)
	# left: outliner / assets / prefabs
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 270
	side.add_theme_constant_override("separation", 0)
	var tabs := TabBar.new()
	tabs.add_tab("大纲")
	tabs.add_tab("素材")
	tabs.add_tab("预制件")
	tabs.tab_alignment = TabBar.ALIGNMENT_CENTER
	side.add_child(tabs)
	var stack := MarginContainer.new()
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(stack)
	outliner = OutlinerPanel.new(self)
	assets = AssetsPanel.new(self)
	prefab_panel = PrefabsPanel.new(self)
	for p in [outliner, assets, prefab_panel]:
		p.size_flags_vertical = Control.SIZE_EXPAND_FILL
		stack.add_child(p)
	assets.visible = false
	prefab_panel.visible = false
	tabs.tab_changed.connect(func(i: int) -> void:
		outliner.visible = i == 0
		assets.visible = i == 1
		prefab_panel.visible = i == 2
		if i == 2:
			prefab_panel.build())
	_side_stack = stack
	split_l.add_child(side)
	var split_r := HSplitContainer.new()
	split_l.add_child(split_r)
	# middle: the viewport
	var mid := Control.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.clip_contents = true
	split_r.add_child(mid)
	vp_container = SubViewportContainer.new()
	vp_container.stretch = true
	vp_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	vp_container.mouse_filter = Control.MOUSE_FILTER_STOP
	vp_container.focus_mode = Control.FOCUS_CLICK
	vp_container.gui_input.connect(_on_vp_input)
	vp_container.set_drag_forwarding(Callable(), _can_drop, _drop)
	vp_container.mouse_exited.connect(func() -> void:
		_hover = {}
		redraw())
	mid.add_child(vp_container)
	vp = SubViewport.new()
	vp.handle_input_locally = false
	vp.msaa_3d = Viewport.MSAA_2X
	vp.physics_object_picking = false
	vp_container.add_child(vp)
	preview = EditorPreview.new()
	preview.name = "Preview"
	vp.add_child(preview)
	rig = CameraRig.new()
	rig.name = "Rig"
	vp.add_child(rig)
	rig.moved.connect(redraw)
	gizmo = EditorGizmo.new()
	vp.add_child(gizmo)
	overlay = EditorOverlay.new(self)
	mid.add_child(overlay)
	drawer = DrawerPanel.new(self)
	drawer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 12)
	drawer.grow_vertical = Control.GROW_DIRECTION_BEGIN
	mid.add_child(drawer)
	_toast = Label.new()
	_toast.add_theme_stylebox_override("normal", EdTheme.box(Color("172127"), EdTheme.LINE, 6, Vector4(12, 6, 12, 6)))
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 16)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_toast.visible = false
	mid.add_child(_toast)
	var nav := VBoxContainer.new()
	nav.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 12)
	nav.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	nav.grow_vertical = Control.GROW_DIRECTION_BEGIN
	for n: Array in [["focus", "框选中的对象  F", func() -> void: focus_selection()], ["layers", "下一层  PageDown", func() -> void: set_layer(preview.cur_layer - 1)]]:
		var b := IconButton.new(n[0], n[1], 32)
		b.add_theme_stylebox_override("normal", EdTheme.box(Color(EdTheme.HULL, 0.82), Color(0, 0, 0, 0), 6))
		b.pressed.connect(n[2])
		nav.add_child(b)
	mid.add_child(nav)
	# right: inspector
	inspector = InspectorPanel.new(self)
	split_r.add_child(inspector)
	col.add_child(HSeparator.new())
	status = StatusBar.new(self)
	col.add_child(status)
	thumbs = EdThumbs.new()
	add_child(thumbs)


# ------------------------------------------------------------------ zones and layers

func _open_zone() -> void:
	selection.clear()
	var z := doc.zone()
	preview.cur_layer = clampi(preview.cur_layer, 0, maxi((z.layers as Array).size() - 1, 0))
	if z.has("spawn"):
		preview.cur_layer = int(z.spawn.l)
	preview.rebuild_all()
	rig.set_deck(preview.grid.layer_y(preview.cur_layer))
	var bb := _zone_bounds()
	rig.target = Vector3(bb.get_center().x, preview.grid.layer_y(preview.cur_layer), bb.get_center().z)
	rig.dist = clampf(maxf(bb.size.x, bb.size.z) * 0.9, 12.0, 70.0)
	rig.ortho_size = clampf(maxf(bb.size.x, bb.size.z) * 0.75, 12.0, 90.0)
	rig.set_mode(view_mode)
	title.refresh()
	_refresh_panels()
	_schedule_validate()


func _zone_bounds() -> AABB:
	var z := doc.zone()
	var rows := 0
	for ly: Dictionary in z.layers:
		rows = maxi(rows, (ly.map as Array).size())
	var y := preview.grid.layer_y(preview.cur_layer)
	return AABB(Vector3(ZoneDefs.X0, y, ZoneDefs.Z0 + int(z.row0) * ZoneDefs.S), Vector3(32, 3, rows * ZoneDefs.S))


func switch_zone(i: int) -> void:
	doc.switch_to(i)


func set_layer(l: int) -> void:
	var n := (doc.zone().layers as Array).size()
	l = clampi(l, 0, n - 1)
	if l == preview.cur_layer:
		return
	preview.cur_layer = l
	preview.rebuild_structure()
	preview.apply_layer_visibility()
	rig.set_deck(preview.grid.layer_y(l))
	title.refresh()
	outliner.refresh()
	redraw()


func set_view_mode(m: String) -> void:
	if m == view_mode:
		return
	if m == "2d":
		rig.ortho_size = clampf(rig.dist * 0.95, 8.0, 140.0)
	else:
		rig.dist = clampf(rig.ortho_size * 1.05, 4.0, 160.0)
	view_mode = m
	rig.set_mode(m)
	toolbar.refresh()
	redraw()


func set_cut(c: String) -> void:
	preview.cut = c
	preview.rebuild_structure()
	redraw()


func set_game_light(on: bool) -> void:
	preview.set_game_light(on)
	redraw()


func set_show_below(on: bool) -> void:
	preview.show_below = on
	preview.rebuild_structure()
	preview.apply_layer_visibility()
	redraw()


func set_show_above(on: bool) -> void:
	preview.show_above = on
	preview.rebuild_structure()
	preview.apply_layer_visibility()
	redraw()


func mode_text() -> String:
	if view_mode == "2d":
		return "2D 俯视 · L%d" % preview.cur_layer
	return "3D · 剖切到 L%d · %s" % [preview.cur_layer, {"full": "全高墙", "half": "半高墙", "low": "轮廓"}[preview.cut]]


# ------------------------------------------------------------------ tools

func set_tool(id: String) -> void:
	if not tools.has(id):
		return
	if tool:
		tool.deactivate()
	tool = tools[id]
	tool.activate()
	toolbar.refresh()
	toolbar.fill_options(tool)
	readout = {}
	redraw()


func refresh_options() -> void:
	toolbar.fill_options(tool)


func start_place(what: Dictionary) -> void:
	set_tool("place")
	(tools.place as EdTool).call("set_what", what)
	vp_container.grab_focus()


func start_patrol() -> void:
	var pt: EdTool = tools.path
	pt.set("kind", 3)
	pt.set("pts", [])
	set_tool("path")


# ------------------------------------------------------------------ selection

func select(refs: Array, sync_tree := true) -> void:
	var clean := []
	for r: Dictionary in refs:
		if not clean.any(func(o: Dictionary) -> bool: return EdObj.same(o, r)):
			clean.append(r)
	selection = clean
	if not clean.is_empty() and clean.all(func(r: Dictionary) -> bool: return r.k != "cell"):
		var l := EdObj.layer_of(doc, clean[0])
		if l != preview.cur_layer and clean.all(func(r: Dictionary) -> bool: return EdObj.layer_of(doc, r) == l):
			set_layer(l)
	_update_handles()
	inspector.refresh()
	if sync_tree:
		outliner.sync_selection()
	redraw()


func toggle_select(r: Dictionary) -> void:
	var out := selection.filter(func(o: Dictionary) -> bool: return not EdObj.same(o, r))
	if out.size() == selection.size():
		out.append(r)
	select(out)


func is_selected(r: Dictionary) -> bool:
	return selection.any(func(o: Dictionary) -> bool: return EdObj.same(o, r))


func focus_selection() -> void:
	if selection.is_empty():
		rig.focus(_zone_bounds())
		return
	var bb := AABB()
	var first := true
	for r: Dictionary in selection:
		var b := EdObj.xform(doc, r) * EdObj.local_box(doc, r, preview.item_box(r.id) if r.k == "item" else AABB())
		bb = b if first else bb.merge(b)
		first = false
	rig.focus(bb)


## Yellow handles for a single selected item / room / stairs / crew patrol.
func _update_handles() -> void:
	handles.clear()
	if selection.size() != 1:
		return
	var r: Dictionary = selection[0]
	var o := doc.get_obj(r)
	if o.is_empty():
		return
	match r.k:
		"item":
			var t := ItemTypes.get_type(o.get("type", ""))
			if t == null or t.handles.is_empty():
				return
			var bb := t.local_box(ItemTypes.params_of(o))
			if bb.size == Vector3.ZERO:
				return
			var xf := EdObj.xform(doc, r)
			var c := bb.get_center()
			var seen := {}
			for h: Array in t.handles:
				var axis: String = h[1]
				if seen.has(axis):
					continue
				seen[axis] = true
				match axis:
					"x":
						handles.append({kind = "size", ref = r, axis = "x", sign = 1.0, pos = xf * Vector3(bb.end.x, c.y, c.z)})
						handles.append({kind = "size", ref = r, axis = "x", sign = -1.0, pos = xf * Vector3(bb.position.x, c.y, c.z)})
					"z":
						handles.append({kind = "size", ref = r, axis = "z", sign = 1.0, pos = xf * Vector3(c.x, c.y, bb.end.z)})
						if t.mount != "wall":
							handles.append({kind = "size", ref = r, axis = "z", sign = -1.0, pos = xf * Vector3(c.x, c.y, bb.position.z)})
					"y":
						handles.append({kind = "size", ref = r, axis = "y", sign = 1.0, pos = xf * Vector3(c.x, bb.end.y, c.z)})
		"room":
			var bb2 := EdObj.room_bounds(doc, r.id)
			if bb2.size == Vector3.ZERO:
				return
			var y := bb2.position.y + 0.6
			var cx := bb2.get_center().x
			var cz := bb2.get_center().z
			handles.append({kind = "room", key = r.id, side = "n", pos = Vector3(cx, y, bb2.position.z)})
			handles.append({kind = "room", key = r.id, side = "s", pos = Vector3(cx, y, bb2.end.z)})
			handles.append({kind = "room", key = r.id, side = "w", pos = Vector3(bb2.position.x, y, cz)})
			handles.append({kind = "room", key = r.id, side = "e", pos = Vector3(bb2.end.x, y, cz)})
		"stairs":
			var xf2 := EdObj.xform(doc, r)
			var bb3 := EdObj.local_box(doc, r)
			handles.append({kind = "stairs", ref = r, axis = "z", sign = 1.0, pos = xf2 * Vector3(0, bb3.size.y - 0.8, bb3.end.z)})
			handles.append({kind = "stairs", ref = r, axis = "x", sign = 1.0, pos = xf2 * Vector3(bb3.end.x, 0.6, bb3.end.z * 0.5)})
		"crew":
			var pts: Array = o.get("patrol", [])
			for i in pts.size():
				var q: Variant = pts[i]
				var ql := int(q.z) if q is Vector3i else int(o.l)
				handles.append({kind = "waypoint", ref = r, index = i, pos = ZoneDefs.cell_center(doc.zone(), ql, Vector2i(q.x, q.y)) + Vector3(0, 0.05, 0)})


func handle_at(screen: Vector2) -> Dictionary:
	var best := {}
	var bd := 11.0
	for h: Dictionary in handles:
		if rig.behind(h.pos):
			continue
		var d := rig.unproject(h.pos).distance_to(screen)
		if d < bd:
			bd = d
			best = h
	return best


# ------------------------------------------------------------------ edits

func _on_doc_changed(what: Dictionary) -> void:
	apply_changes(what)
	title.refresh()
	_dirty_panels = true
	_schedule_validate()
	drawer.refresh()


## Rebuilds what an edit touched (also used live while dragging).
func apply_changes(what: Dictionary) -> void:
	var all: bool = what.get("all", false)
	if all or what.get("structure", false):
		preview.rebuild_structure()
	if all or what.get("items_all", false):
		preview.rebuild_items([], true)
	elif what.has("items"):
		preview.rebuild_items(what.items)
	if all or what.get("crew", false):
		preview.rebuild_crew()
	if all or what.get("markers", false) or what.get("structure", false):
		preview.rebuild_markers()
	# the selection may refer to things that are gone
	selection = selection.filter(func(r: Dictionary) -> bool: return r.k == "cell" or not doc.get_obj(r).is_empty())
	_update_handles()
	redraw()


## During a drag: cheap updates every frame, the shell at most every 0.12 s.
func live_update(what: Dictionary) -> void:
	if what.has("items"):
		for id in what.items:
			var it := doc.find_item(id)
			if not it.is_empty():
				if preview._item_hash.get(id, "") == str(it.type, it.get("p", {}), it.seed):
					preview.move_item(it)
				else:
					preview.rebuild_items([id])
	if what.get("items_all", false):
		for it2: Dictionary in doc.zone().items:
			preview.move_item(it2)
	if what.get("crew", false):
		preview.rebuild_crew()
	if what.get("markers", false):
		preview.rebuild_markers()
	if what.get("structure", false):
		if _rebuild_structure_t < 0.0:
			_rebuild_structure_t = 0.12
	_update_handles()
	redraw()


func delete_selection() -> void:
	if selection.is_empty():
		return
	var refs := selection.filter(func(r: Dictionary) -> bool: return r.k != "spawn" and r.k != "cell")
	if refs.is_empty():
		return
	doc.edit("删除 %d 个对象" % refs.size(), {all = true}, func() -> void: ops.delete(refs))
	select([])


func duplicate_selection() -> void:
	if selection.is_empty():
		return
	var made := []
	doc.edit("复制", {items_all = true, crew = true}, func() -> void: made = ops.duplicate(selection, Vector3(snap.step, 0, snap.step)))
	select(made)


## Random small nudges to the selected items (one history step).
func jitter_selection() -> void:
	var items := selection.filter(func(r: Dictionary) -> bool: return r.k == "item")
	if items.is_empty():
		toast("先选中要微调的物件")
		return
	doc.edit("随机微调", {items_all = true}, func() -> void: ops.jitter(items))


func clear_room(key: String) -> void:
	var ids := []
	var l := int(key.get_slice(":", 0))
	var t := key.get_slice(":", 1)
	for it: Dictionary in doc.zone().items:
		if int(it.get("layer", 0)) == l and preview.grid.ch(l, preview.grid.cell_of(it.pos)) == t:
			ids.append(it.id)
	doc.edit("清空房间", {items_all = true}, func() -> void:
		doc.zone().items = (doc.zone().items as Array).filter(func(it: Dictionary) -> bool: return not ids.has(it.id)))
	inspector.refresh()


## Lays out an empty room once with its type's furnishing.
func auto_furnish(key: String) -> void:
	var lay := preview.lay
	var r: Dictionary = lay.rooms.get(key, {})
	if r.is_empty():
		return
	var mo := []
	for m: Dictionary in lay.mouths:
		if (m.c + m.dir) in r.cells and int(m.l) == int(r.layer):
			mo.append(m)
	var f := Furnisher.new()
	f.rng.seed = randi()
	f.layer = r.layer
	RoomTypes.get_type(r.type).furnish(RoomBox.new(r, mo), f)
	var made := []
	doc.edit("自动摆放 %s" % RoomTypes.get_type(r.type).name, {items_all = true}, func() -> void:
		for it: Dictionary in f.items:
			it.erase("room")
			made.append(ops.add_item(it.type, it.pos, it.yaw, int(it.layer), it.p)))
	toast("摆了 %d 件，都是普通物件，可以再调整" % made.size())
	select(made)


func run_dresser(d: Dresser, only: Array) -> void:
	var f := Furnisher.new()
	f.rng.seed = randi()
	d.dress(preview.lay, f, only)
	var made := []
	doc.edit(d.name, {items_all = true}, func() -> void:
		for it: Dictionary in f.items:
			made.append(ops.add_item(it.type, it.pos, it.yaw, int(it.layer), it.p)))
	toast("%s：放了 %d 件" % [d.name, made.size()])
	select(made)


func run_dresser_menu() -> void:
	var pop := PopupMenu.new()
	var list: Array = DresserTypes.all().values()
	for i in list.size():
		pop.add_item("%s（整个区域）" % (list[i] as Dresser).name, i)
	pop.id_pressed.connect(func(i: int) -> void: run_dresser(list[i], []))
	add_child(pop)
	pop.popup(Rect2i(Vector2i(get_global_mouse_position()), Vector2i(220, 10)))
	pop.popup_hide.connect(func() -> void: pop.queue_free())


func fit_prefab(data: Dictionary) -> void:
	var key := ""
	for r: Dictionary in selection:
		if r.k == "room":
			key = r.id
	if key == "":
		toast("先选中要摆进去的房间")
		return
	var made := []
	doc.edit("摆入预制件 %s" % data.get("name", ""), {items_all = true}, func() -> void: made = prefabs.fit_room(data, key))
	select(made)


func save_prefab_dialog() -> void:
	if selection.is_empty():
		toast("先选中物件或一个房间")
		return
	var dlg := AcceptDialog.new()
	dlg.title = "存为预制件"
	var v := VBoxContainer.new()
	var l := Label.new()
	l.text = "名字"
	v.add_child(l)
	var e := LineEdit.new()
	e.text = EdObj.label(doc, selection[0])
	e.custom_minimum_size.x = 260
	v.add_child(e)
	dlg.add_child(v)
	dlg.ok_button_text = "保存"
	add_child(dlg)
	dlg.confirmed.connect(func() -> void:
		var f := prefabs.save_selection(e.text.strip_edges())
		if f != "":
			toast("已保存预制件 %s" % f)
			prefab_panel.build()
		dlg.queue_free())
	dlg.canceled.connect(func() -> void: dlg.queue_free())
	dlg.popup_centered()
	e.grab_focus()
	e.select_all()


func goto_issue(i: Dictionary) -> void:
	var l := int(i.get("layer", 0))
	if l != preview.cur_layer:
		set_layer(l)
	var r: Dictionary = i.get("ref", {})
	if not r.is_empty():
		select([r])
		focus_selection()
	else:
		rig.focus(AABB(i.at - Vector3(2, 0, 2), Vector3(4, 2, 4)))


func open_zone_settings() -> void:
	ZoneSettings.open(self)


func play(from_camera := false) -> void:
	var at := Vector4.INF
	if from_camera:
		var p: Variant = rig.on_plane(vp.get_visible_rect().size * 0.5, preview.grid.layer_y(preview.cur_layer))
		if p != null:
			at = Vector4(p.x, (p as Vector3).y + 0.1, p.z, rig.yaw)
	var pid := Playtest.run(doc, at)
	toast("试玩已启动（进程 %d），用的是编辑器里当前的地图" % pid if pid > 0 else "试玩启动失败")


func save() -> void:
	var err := doc.save_all()
	toast("已保存" if err == OK else "保存失败：%s" % error_string(err))
	title.refresh()


func toast(text: String) -> void:
	_toast.text = text
	_toast.visible = true
	_toast_t = 3.5


func toggle_drawer(page: String) -> void:
	drawer.show_page(page)


# ------------------------------------------------------------------ menus

func menus() -> Array:
	return [
		["文件", [["保存全部", save, "Ctrl+S"], ["重新载入（放弃未保存的改动）", func() -> void:
			doc.load_all()
			_open_zone(), ""], [], ["区域设置…", open_zone_settings, ""], ["退出编辑器", func() -> void: get_tree().quit(), ""]]],
		["编辑", [["撤销", func() -> void: doc.undo(), "Ctrl+Z"], ["重做", func() -> void: doc.redo(), "Ctrl+Shift+Z"], [],
			["复制", duplicate_selection, "Ctrl+D"], ["删除", delete_selection, "Del"], ["随机微调选中的物件", jitter_selection, ""], [],
			["取消选择", func() -> void: select([]), "Esc"]]],
		["视图", [["3D", func() -> void: set_view_mode("3d"), "Tab"], ["2D 俯视", func() -> void: set_view_mode("2d"), "Tab"], [],
			["上一层", func() -> void: set_layer(preview.cur_layer + 1), "PageUp"], ["下一层", func() -> void: set_layer(preview.cur_layer - 1), "PageDown"],
			["框住选中", focus_selection, "F"], [], ["编辑光照", func() -> void: set_game_light(false), ""], ["游戏光照", func() -> void: set_game_light(true), ""]]],
		["工具", [["布置走廊设施（整个区域）", func() -> void: run_dresser(DresserTypes.get_type("corridor"), []), ""],
			["布置步道笼灯（整个区域）", func() -> void: run_dresser(DresserTypes.get_type("walkway"), []), ""], [],
			["从出生点试玩", func() -> void: play(), "F5"], ["从镜头下方试玩", func() -> void: play(true), "Shift+F5"]]],
		["帮助", [["快捷键", _show_keys, "F1"]]],
	]


func _show_keys() -> void:
	var dlg := AcceptDialog.new()
	dlg.title = "快捷键"
	var l := Label.new()
	l.text = "\n".join([
		"Q 选择 / 移动　E 旋转　B 画空间　P 画路径",
		"右键拖动 环绕　中键或 Shift+右键 平移　滚轮 缩放　按住右键 WASD/QE 飞行",
		"Tab 3D / 2D　PageUp / PageDown 换楼层　F 框住选中",
		"Ctrl+Z 撤销　Ctrl+Shift+Z 重做　Ctrl+S 保存　Ctrl+D 复制　Del 删除",
		"方向键 微调（Alt 细调）　按住 Ctrl 暂停吸附　放置时 R 旋转 90°、Shift 连续放",
		"F5 试玩　Shift+F5 从镜头下方试玩"])
	dlg.add_child(l)
	add_child(dlg)
	dlg.popup_centered()
	dlg.confirmed.connect(func() -> void: dlg.queue_free())


# ------------------------------------------------------------------ input

func vp_mouse() -> Vector2:
	return _mouse


func _on_vp_input(ev: InputEvent) -> void:
	if ev is InputEventMouse:
		_mouse = (ev as InputEventMouse).position
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
		vp_container.grab_focus()
	if rig.handle(ev):
		accept_event()
		redraw()
		return
	if tool.input(ev):
		accept_event()
		return
	if ev is InputEventMouseMotion:
		_hover = picker.pick((ev as InputEventMouseMotion).position)
		_update_status()
		redraw()


func _can_drop(at: Vector2, data: Variant) -> bool:
	if not (data is Dictionary and (data as Dictionary).has("place")):
		return false
	_mouse = at
	if tool.id != "place" or (tools.place as EdTool).get("what") != data.place:
		start_place(data.place)
	(tools.place as EdTool).call("_update", at)
	redraw()
	return true


func _drop(at: Vector2, data: Variant) -> void:
	var pt: EdTool = tools.place
	pt.call("_update", at)
	if (pt.get("_at") as Dictionary).get("valid", false):
		pt.call("_place")
	set_tool("select")


## Tab would move GUI focus; here it toggles 3D / 2D unless a text box is being typed in.
func _input(ev: InputEvent) -> void:
	var k := ev as InputEventKey
	if k == null or not k.pressed or k.echo or k.keycode != KEY_TAB:
		return
	var f := get_viewport().gui_get_focus_owner()
	if f is LineEdit or f is TextEdit or f is SpinBox:
		return
	set_view_mode("2d" if view_mode == "3d" else "3d")
	get_viewport().set_input_as_handled()


func _unhandled_key_input(ev: InputEvent) -> void:
	var k := ev as InputEventKey
	if not k.pressed or k.echo:
		return
	var f := get_viewport().gui_get_focus_owner()
	if f is LineEdit or f is TextEdit or (f is SpinBox):
		return
	if tool.input(ev):
		accept_event()
		return
	var ctrl := k.ctrl_pressed or k.meta_pressed
	match k.keycode:
		KEY_S:
			if ctrl:
				save()
		KEY_Z:
			if ctrl:
				if k.shift_pressed:
					doc.redo()
				else:
					doc.undo()
		KEY_Y:
			if ctrl:
				doc.redo()
		KEY_D:
			if ctrl:
				duplicate_selection()
		KEY_DELETE, KEY_BACKSPACE:
			delete_selection()
		KEY_F:
			focus_selection()
		KEY_PAGEUP:
			set_layer(preview.cur_layer + 1)
		KEY_PAGEDOWN:
			set_layer(preview.cur_layer - 1)
		KEY_ESCAPE:
			if tool.id != "select":
				set_tool("select")
			else:
				select([])
		KEY_F5:
			play(k.shift_pressed)
		KEY_F1:
			_show_keys()
		_:
			if not ctrl and not rig.is_dragging():
				for t: EdTool in tools.values():
					if t.key == k.keycode and t.on_toolbar:
						set_tool(t.id)
						break
	accept_event()


# ------------------------------------------------------------------ frame

func redraw() -> void:
	_dirty_draw = true


func _process(delta: float) -> void:
	if _toast_t > 0.0:
		_toast_t -= delta
		if _toast_t <= 0.0:
			_toast.visible = false
	if _rebuild_structure_t >= 0.0:
		_rebuild_structure_t -= delta
		if _rebuild_structure_t < 0.0:
			preview.rebuild_structure()
			preview.rebuild_markers()
	if _validate_t >= 0.0:
		_validate_t -= delta
		if _validate_t < 0.0:
			_validate()
	if _dirty_panels:
		_dirty_panels = false
		_refresh_panels()
	if not _patrol_preview.is_empty():
		_patrol_preview.t = float(_patrol_preview.t) + delta
		_dirty_draw = true
	if show_grid and snap.grid_on and (tool.id == "place" or tool.id == "path"):
		_dirty_draw = true             # the fine grid follows the cursor
	# keep drag readouts and handles glued to the view
	if _dirty_draw or rig.is_dragging():
		_dirty_draw = false
		_draw_gizmo()
		overlay.queue_redraw()


func _refresh_panels() -> void:
	outliner.refresh()
	inspector.refresh()
	toolbar.refresh()
	_update_status()


func _schedule_validate() -> void:
	_validate_t = 0.35


func _validate() -> void:
	var boxes := {}
	for it: Dictionary in doc.zone().items:
		boxes[it.id] = rel.world_box(it.id)
	var lay := ShipLayout.new(null, doc.zi, doc.zone())
	lay.prepare()
	issues = MapValidator.new().run(doc.zi, doc.zone(), lay, boxes)
	var ne := issues.filter(func(i: Dictionary) -> bool: return i.sev == "err").size()
	status.set_issues(ne, issues.size() - ne)
	drawer.refresh()
	redraw()


func _update_status() -> void:
	var p: Variant = rig.on_plane(vp_mouse(), preview.grid.layer_y(preview.cur_layer)) if preview.grid else null
	if p != null:
		var c := preview.grid.cell_of(p)
		status.pos_label.text = "格 (%d, %d)  世界 (%.2f, %.2f, %.2f)  %s" % [c.x, c.y + int(doc.zone().row0), p.x, p.y, p.z, EdObj.space_name(doc.zone(), preview.cur_layer, c)]
	status.snap_label.text = "吸附 " + (snap.note if snap.note != "" else ("网格 %s m" % str(snap.step) if snap.grid_on else "关"))
	status.sel_label.text = "选中 %d" % selection.size() if not selection.is_empty() else ""
	status.time_label.text = "重建 %.0f ms" % maxf(preview.structure_ms, preview.items_ms)
	status.hint_label.text = "" if _hover.is_empty() else EdObj.label(doc, _hover.ref)


func _draw_gizmo() -> void:
	gizmo.clear()
	# hover and selection boxes
	if not _hover.is_empty() and not (_hover.ref as Dictionary).is_empty() and not is_selected(_hover.ref) and tool.id == "select":
		var hr: Dictionary = _hover.ref
		if hr.k != "room" and hr.k != "cell":
			gizmo.box(EdObj.xform(doc, hr), EdObj.local_box(doc, hr, preview.item_box(hr.id) if hr.k == "item" else AABB()), Color(EdTheme.INK, 0.45))
	for r: Dictionary in selection:
		if doc.get_obj(r).is_empty() and r.k != "cell":
			continue
		var xf := EdObj.xform(doc, r)
		var bb := EdObj.local_box(doc, r, preview.item_box(r.id) if r.k == "item" else AABB())
		gizmo.box(xf, bb, EditorGizmo.YEL)
		if r.k == "item" and selection.size() == 1:
			for cid in rel.children_of(r.id):
				var cr := EdObj.ref("item", cid)
				gizmo.box(EdObj.xform(doc, cr), EdObj.local_box(doc, cr, preview.item_box(cid)), Color(EdTheme.SAFETY, 0.45))
			var wa := rel.wall_anchor(r.id)
			if not wa.is_empty():
				var f: Dictionary = wa.face
				var y := preview.grid.layer_y(int(doc.get_obj(r).get("layer", 0))) + 0.04
				var a := Vector3(f.a0, y, f.at) if f.along_x else Vector3(f.at, y, f.a0)
				var b := Vector3(f.a1, y, f.at) if f.along_x else Vector3(f.at, y, f.a1)
				gizmo.line(a, b, EditorGizmo.YEL)
	# crew sight and patrols
	for c: Dictionary in doc.zone().crew:
		var l := int(c.l)
		if (l > preview.cur_layer and not preview.show_above) or (l < preview.cur_layer and not preview.show_below):
			continue
		var cref := EdObj.ref("crew", c.id)
		var sel := is_selected(cref)
		if show_patrols and not (c.get("patrol", []) as Array).is_empty() and (sel or l == preview.cur_layer):
			var prev: Variant = null
			for q: Variant in c.patrol:
				var ql := int(q.z) if q is Vector3i else l
				var p := ZoneDefs.cell_center(doc.zone(), ql, Vector2i(q.x, q.y)) + Vector3(0, 0.06, 0)
				if prev != null:
					gizmo.dashed(prev, p, EditorGizmo.YEL if sel else Color(EditorGizmo.COLD, 0.6), 0.35)
				prev = p
			var q0: Variant = c.patrol[0]
			var p0 := ZoneDefs.cell_center(doc.zone(), int(q0.z) if q0 is Vector3i else l, Vector2i(q0.x, q0.y)) + Vector3(0, 0.06, 0)
			if prev != null and (c.patrol as Array).size() > 2:
				gizmo.dashed(prev, p0, EditorGizmo.YEL if sel else Color(EditorGizmo.COLD, 0.35), 0.35)
		if (show_cones and sel) or (show_all_cones and l == preview.cur_layer):
			_cones(c)
	if show_grid:
		_grid_lines()
	_light_ranges()
	if not _patrol_preview.is_empty():
		_patrol_dot()
	(tool as EdTool).draw_gizmo(gizmo)
	gizmo.commit()


## Faint 2 m lines over the current deck (structure cells), and the finer snap step in a small
## square round the cursor while grid snapping is on.
func _grid_lines() -> void:
	var g := preview.grid
	var l := preview.cur_layer
	var m: Array = doc.zone().layers[l].map
	if m.is_empty():
		return
	var y := g.layer_y(l) + 0.02
	var S := ZoneDefs.S
	var x0 := ZoneDefs.X0
	var z0 := ZoneDefs.Z0 + int(doc.zone().row0) * S
	var w := (m[0] as String).length()
	var h := m.size()
	var col := Color(EditorGizmo.COLD, 0.13)
	for c in w + 1:
		gizmo.line(Vector3(x0 + c * S, y, z0), Vector3(x0 + c * S, y, z0 + h * S), col)
	for r in h + 1:
		gizmo.line(Vector3(x0, y, z0 + r * S), Vector3(x0 + w * S, y, z0 + r * S), col)
	if not snap.grid_on or snap.step >= S or (tool.id != "place" and not rig.is_dragging() and tool.id != "path"):
		return
	var p: Variant = rig.on_plane(vp_mouse(), g.layer_y(l))
	if p == null:
		return
	var st: float = snap.step
	var n := clampi(int(2.0 / st), 2, 16)
	var cx := snappedf((p as Vector3).x, st)
	var cz := snappedf((p as Vector3).z, st)
	var fine := Color(EditorGizmo.COLD, 0.22)
	for i in range(-n, n + 1):
		gizmo.line(Vector3(cx + i * st, y, cz - n * st), Vector3(cx + i * st, y, cz + n * st), fine)
		gizmo.line(Vector3(cx - n * st, y, cz + i * st), Vector3(cx + n * st, y, cz + i * st), fine)


## Where each light reaches on its deck: a ring for omni lights, the cone's footprint for spots.
## Selected lights always; every light on the deck with show_light_ranges.
func _light_ranges() -> void:
	var g := preview.grid
	for it: Dictionary in doc.zone().items:
		var sel := is_selected(EdObj.ref("item", it.id))
		if not sel and not (show_light_ranges and int(it.get("layer", 0)) == preview.cur_layer):
			continue
		var node: Node = preview.item_nodes.get(it.id)
		if node == null:
			continue
		var fy := g.layer_y(int(it.get("layer", 0))) + 0.05
		for li: Node in node.find_children("*", "Light3D", true, false):
			var lp := (li as Node3D).global_position
			var hgt := maxf(lp.y - fy, 0.05)
			var r := 0.0
			if li is OmniLight3D:
				var rr := (li as OmniLight3D).omni_range
				r = sqrt(maxf(rr * rr - hgt * hgt, 0.0))
			elif li is SpotLight3D:
				var sp := li as SpotLight3D
				r = minf(hgt * tan(deg_to_rad(minf(sp.spot_angle, 85.0))), sp.spot_range)
			if r > 0.05:
				gizmo.circle(Vector3(lp.x, fy, lp.z), r, Color(EditorGizmo.COLD, 0.55 if sel else 0.25), 40)


## Starts (or stops) a dot walking the crew member's patrol at walking pace, once round.
func preview_patrol(id: String) -> void:
	_patrol_preview = {} if _patrol_preview.get("id", "") == id else {id = id, t = 0.0}
	redraw()


func _patrol_points(c: Dictionary) -> Array:
	var pts := []
	for q: Variant in c.get("patrol", []):
		var ql := int(q.z) if q is Vector3i else int(c.l)
		pts.append(ZoneDefs.cell_center(doc.zone(), ql, Vector2i(q.x, q.y)) + Vector3(0, 0.08, 0))
	if pts.size() > 2:
		pts.append(pts[0])
	return pts


func _patrol_dot() -> void:
	var c := doc.get_obj(EdObj.ref("crew", _patrol_preview.id))
	var pts := _patrol_points(c)
	if pts.size() < 2:
		_patrol_preview = {}
		return
	var dist := float(_patrol_preview.t) * 1.35          # crew.gd WALK
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var seg := a.distance_to(b)
		if dist <= seg:
			var p := a.lerp(b, dist / maxf(seg, 0.001))
			gizmo.circle(p, 0.35, EditorGizmo.YEL, 20)
			gizmo.circle(p, 0.18, EditorGizmo.YEL, 12)
			gizmo.line(p, p + (b - a).normalized() * 0.6, EditorGizmo.YEL)
			return
		dist -= seg
	_patrol_preview = {}


## The crew member's sight cones on the floor, cut short by walls.
func _cones(c: Dictionary) -> void:
	var xf := EdObj.xform(doc, EdObj.ref("crew", c.id))
	var eye := xf.origin + Vector3(0, 1.0, 0)
	var fwd := -xf.basis.z
	var space := preview.get_world_3d().direct_space_state
	for spec: Array in [[deg_to_rad(60.0), 2.6, Color(EditorGizmo.RED, 0.12), 24], [deg_to_rad(10.0), 5.5, Color(EditorGizmo.RED, 0.32), 8]]:
		var pts := [xf.origin + Vector3(0, 0.04, 0)]
		for i in int(spec[3]) + 1:
			var a := -float(spec[0]) + 2.0 * float(spec[0]) * i / int(spec[3])
			var d := fwd.rotated(Vector3.UP, a)
			var q := PhysicsRayQueryParameters3D.create(eye, eye + d * float(spec[1]))
			q.collision_mask = 1
			var hit := space.intersect_ray(q)
			var reach := float(spec[1]) if hit.is_empty() else eye.distance_to(hit.position)
			pts.append(xf.origin + d * reach + Vector3(0, 0.04, 0))
		gizmo.fan(pts, spec[2])
	gizmo.circle(xf.origin + Vector3(0, 0.04, 0), 1.3, Color(EditorGizmo.RED, 0.5), 32)
