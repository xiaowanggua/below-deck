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
var show_grid := false              ## 2 m deck grid, and the snap-step grid round the cursor (G)
var show_light_ranges := false      ## every light's footprint on the floor (selected lights always)
var show_ducts := true              ## crawl ducts drawn through the walls, and clickable there
var _patrol_preview := {}           ## {id, t}: a dot walking the selected crew member's route
## How each view is drawn. "game": the game's environment, lights and grade, walls to full height with
## ceilings and every deck built (fly anywhere); "edit": flat bright light and a cutaway. Z toggles.
var render := {"3d": "game", "2d": "edit"}
var cut_pref := {"game": "full", "edit": "half", "2d": "half"}
var _post: ColorRect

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
var axis_hover := ""             ## X / Y / Z arrow under the pointer (select tool)
var _mouse := Vector2.ZERO        ## last pointer position over the viewport (from its events)
var _pointer_in_vp := false       ## the pointer is over the 3D / 2D view (from its events)
var agent: AgentBridge            ## HTTP bridge for agents (null with --no-agent)
var live: LiveReload             ## picks up script / map files written by an agent or another tool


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
	# agent bridge: commands over HTTP on 127.0.0.1 (see scripts/editor/agent/agent_bridge.gd)
	if not OS.get_cmdline_user_args().has("--no-agent"):
		agent = AgentBridge.new()
		agent.name = "AgentBridge"
		add_child(agent)
	if not OS.get_cmdline_user_args().has("--no-live"):
		live = LiveReload.new()
		live.name = "LiveReload"
		live.ed = self
		add_child(live)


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
		_pointer_in_vp = false
		_hover = {}
		axis_hover = ""
		redraw())
	mid.add_child(vp_container)
	vp = SubViewport.new()
	vp.handle_input_locally = false
	vp.msaa_3d = Viewport.MSAA_2X
	vp.positional_shadow_atlas_size = 4096
	vp.physics_object_picking = false
	vp_container.add_child(vp)
	preview = EditorPreview.new()
	preview.name = "Preview"
	vp.add_child(preview)
	rig = CameraRig.new()
	rig.name = "Rig"
	vp.add_child(rig)
	rig.moved.connect(redraw)
	rig.fly_ok = _can_fly
	rig.shell = preview.structure_root
	gizmo = EditorGizmo.new()
	vp.add_child(gizmo)
	# the game's film grade over the 3D view in game rendering
	var post_layer := CanvasLayer.new()
	vp.add_child(post_layer)
	_post = ColorRect.new()
	_post.set_anchors_preset(Control.PRESET_FULL_RECT)
	_post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pm := ShaderMaterial.new()
	pm.shader = load("res://shaders/postfx.gdshader")
	_post.material = pm
	_post.visible = false
	post_layer.add_child(_post)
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
	_sync_view_flags()
	preview.reset_layers()
	# set the mask from the zone data: at startup the preview's layout does not exist yet, so
	# asking it for the deck count would find none and leave the ship half-hidden
	var deck_n := (z.layers as Array).size()
	if _is_game() and preview.cut == "full":
		for l in deck_n:
			preview.set_layer_on(l, true)   # game rendering starts with the whole ship visible
	else:
		preview.ensure_layer_on(preview.cur_layer)
	preview.rebuild_all()
	rig.set_deck(preview.grid.layer_y(preview.cur_layer))
	var bb := _zone_bounds()
	rig.target = Vector3(bb.get_center().x, preview.grid.layer_y(preview.cur_layer), bb.get_center().z)
	rig.ortho_size = clampf(maxf(bb.size.x, bb.size.z) * 0.75, 12.0, 90.0)
	# 3D starts where the player would: at the spawn, at eye height
	if z.get("spawn") is Dictionary:
		var sp: Dictionary = z.spawn
		var at := EdObj.xform(doc, EdObj.ref("spawn", "spawn")).origin
		rig.stand_at(Vector3(at.x, preview.grid.layer_y(int(sp.l)), at.z), float(sp.get("yaw", 0.0)))
	else:
		rig.eye = bb.get_center() + Vector3(0, 12, 18)
		rig.pitch = -35.0
	rig.set_mode(view_mode)
	preview.set_game_light(_is_game())
	_post.visible = _is_game()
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
	preview.ensure_layer_on(l)
	if preview.shell_depends_on_layer():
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
		rig.target = rig.view_center_on_deck()
	else:
		# step into the 3D view where the 2D view was centred
		rig.eye = Vector3(rig.target.x, preview.grid.layer_y(preview.cur_layer) + 1.6, rig.target.z)
		rig.pitch = -12.0
	view_mode = m
	rig.set_mode(m)
	_apply_view()
	toolbar.refresh()


## PageUp / PageDown: in the 3D game view the camera climbs or drops a deck along with it.
func step_layer(dl: int) -> void:
	var from := preview.cur_layer
	var y0 := preview.grid.layer_y(from)
	set_layer(from + dl)
	if view_mode == "3d" and preview.cur_layer != from and not preview.shell_depends_on_layer():
		rig.eye.y += preview.grid.layer_y(preview.cur_layer) - y0
		rig.set_mode("3d")


func _is_game() -> bool:
	return render[view_mode] == "game"


func _view_key() -> String:
	return "2d" if view_mode == "2d" else String(render["3d"])


## Cutaway and decks to build for the current view and render.
func _sync_view_flags() -> bool:
	var c: String = cut_pref[_view_key()]
	if view_mode == "2d" and c == "full":
		c = "half"              # the ceilings would hide the plan
	var changed := preview.cut != c
	preview.cut = c
	return changed


func _apply_view() -> void:
	var game := _is_game()
	preview.set_game_light(game)
	_post.visible = game
	if _sync_view_flags():
		preview.rebuild_structure()
		preview.apply_layer_visibility()
	redraw()


## [ / ]: brightness of the game rendering (1x = the game).
func set_brightness(v: float) -> void:
	preview.set_brightness(v)
	toast("亮度 ×%.2f" % preview.brightness if preview.brightness != 1.0 else "亮度 ×1（和游戏一样）")
	redraw()


## Z: game rendering <-> edit lighting for the current view.
func toggle_render() -> void:
	set_game_light(not _is_game())
	toast("游戏渲染" if _is_game() else "编辑光照")


func set_cut(c: String) -> void:
	cut_pref[_view_key()] = c
	_apply_view()


## The keyboard may fly the camera: pointer over the view, no text box or dialog, no Ctrl / Cmd / Alt.
func _can_fly() -> bool:
	if Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_META) or Input.is_key_pressed(KEY_ALT):
		return false
	var f := get_viewport().gui_get_focus_owner()
	if f is LineEdit or f is TextEdit or f is SpinBox:
		return false
	if not get_viewport().get_embedded_subwindows().is_empty():
		return false
	return _pointer_in_vp or vp_container.has_focus()


func set_game_light(on: bool) -> void:
	render[view_mode] = "game" if on else "edit"
	_apply_view()
	toolbar.refresh()


func set_show_below(on: bool) -> void:
	preview.set_layers_below(on)
	preview.rebuild_structure()
	preview.apply_layer_visibility()
	redraw()


## One deck on or off (the view popover lists a checkbox per deck).
func set_layer_visible(l: int, on: bool) -> void:
	preview.set_layer_on(l, on)
	preview.rebuild_structure()
	preview.apply_layer_visibility()
	redraw()


func show_all_layers() -> void:
	preview.show_all_layers()
	preview.rebuild_structure()
	preview.apply_layer_visibility()
	redraw()


func only_current_layer() -> void:
	preview.only_layer(preview.cur_layer)
	preview.rebuild_structure()
	preview.apply_layer_visibility()
	redraw()


func set_show_above(on: bool) -> void:
	preview.set_layers_above(on)
	preview.rebuild_structure()
	preview.apply_layer_visibility()
	redraw()


func mode_text() -> String:
	if view_mode == "2d":
		return "2D 俯视 · L%d" % preview.cur_layer
	var look := ("游戏渲染" + (" ×%.1f 亮度" % preview.brightness if preview.brightness > 1.0 else "")) if _is_game() else "编辑光照"
	if preview.cut == "full":
		return "3D · %s · 在 L%d · 飞行 %.1f m/s" % [look, preview.cur_layer, rig.speed]
	return "3D · %s · 剖切到 L%d · %s · 飞行 %.1f m/s" % [look, preview.cur_layer, {"half": "半高墙", "low": "轮廓"}[preview.cut], rig.speed]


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
	# one object: look at its front (items, crew, doors all face +Z locally)
	var face := NAN
	if selection.size() == 1 and selection[0].k != "room":
		face = rad_to_deg(EdObj.xform(doc, selection[0]).basis.get_euler().y)
	rig.focus(bb, face)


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


## Where the 3-axis move gizmo sits: the first selected object, for props and crew only.
func gizmo_anchor() -> Variant:
	if tool == null or tool.id != "select" or selection.is_empty():
		return null
	for r: Dictionary in selection:
		if not r.k in ["item", "crew"]:
			return null
	return ops.anchor_of(selection[0])


## World length of the arrows (grows with the camera distance, like other editors).
func gizmo_len() -> float:
	var a: Variant = gizmo_anchor()
	if a == null:
		return 1.0
	return clampf(rig.cam.global_position.distance_to(a) * 0.14, 0.6, 4.0)


static func axis_vector(ax: String) -> Vector3:
	match ax:
		"x": return Vector3.RIGHT
		"y": return Vector3.UP
		"z": return Vector3.BACK
	return Vector3.ZERO


## Screen segment of one arrow: {a, b, behind}, or {} when nothing is selected.
func axis_segment(ax: String, anchor: Variant = null, length := -1.0) -> Dictionary:
	var a: Variant = anchor if anchor != null else gizmo_anchor()
	if a == null:
		return {}
	var l := length if length > 0.0 else gizmo_len()
	var b: Vector3 = (a as Vector3) + axis_vector(ax) * l
	return {a = rig.unproject(a as Vector3), b = rig.unproject(b), behind = rig.behind(b)}


## Which arrow the pointer is on ("" when none). Points near the origin stay free for picking.
func axis_at(screen: Vector2) -> String:
	var a: Variant = gizmo_anchor()
	if a == null:
		return ""
	if rig.unproject(a as Vector3).distance_to(screen) < 12.0:
		return ""
	var best := ""
	var bd := 9.0
	for ax: String in ["x", "y", "z"]:
		var seg: Dictionary = axis_segment(ax, a)
		if seg.is_empty() or bool(seg.behind):
			continue
		var d := Geometry2D.get_closest_point_to_segment(screen, seg.a, seg.b).distance_to(screen)
		if d < bd:
			bd = d
			best = ax
	return best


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
		var dy := preview.grid.layer_y(preview.cur_layer)
		var p: Vector3 = rig.view_center_on_deck() if view_mode == "2d" else rig.eye
		if view_mode == "3d" and (rig.eye.y < dy or rig.eye.y > dy + 3.5):
			p = rig.view_center_on_deck()     # flying outside: start where the view points
		at = Vector4(p.x, dy + 0.1, p.z, rig.yaw)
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

func _exit_tree() -> void:
	Playtest.shutdown()


func menus() -> Array:
	return [
		["文件", [["保存全部", save, "Ctrl+S"], ["检查外部修改（脚本 / 地图）", func() -> void: if live: live.check(true), ""],
			["重新载入（放弃未保存的改动）", func() -> void:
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
		["帮助", [["快捷键", _show_keys, "F1"], ["Agent 接口…", _show_agent, ""]]],
	]


func _show_agent() -> void:
	var dlg := AcceptDialog.new()
	dlg.title = "Agent 接口"
	var l := Label.new()
	if agent and agent.is_running():
		l.text = "\n".join(["运行中：http://127.0.0.1:%d（只接受本机连接，令牌在 .godot/agent_bridge.json）" % agent.port,
			"%d 个命令：%s" % [agent.commands.size(), ", ".join(agent.commands.keys())],
			"", "MCP：项目根目录的 .mcp.json 已注册 below-deck-editor（python3 tools/agent/editor_bridge.py mcp）",
			"命令行：python3 tools/agent/editor_bridge.py call status",
			"项目说明与 agent 规则：AGENTS.md（Claude Code 通过 CLAUDE.md 自动读入）"])
	else:
		l.text = "没有运行（用 --no-agent 启动，或端口被占用）"
	dlg.add_child(l)
	add_child(dlg)
	dlg.popup_centered()
	dlg.confirmed.connect(func() -> void: dlg.queue_free())


func _show_keys() -> void:
	var dlg := AcceptDialog.new()
	dlg.title = "快捷键"
	var l := Label.new()
	l.text = "\n".join([
		"V 选择 / 移动　R 旋转　B 画空间　P 画路径",
		"3D 自由飞行：按住右键转视角　WASD 移动　E / 空格 上升　Q / C 下降　Shift 加速",
		"　滚轮 前进后退（按住右键时调飞行速度）　中键 平移　Alt+左键 绕视图中心旋转",
		"Tab 3D / 2D　PageUp / PageDown 换楼层　F 框住选中　Z 游戏渲染 / 编辑光照　[ ] 游戏渲染亮度　G 网格",
		"Ctrl+Z 撤销　Ctrl+Shift+Z 重做　Ctrl+S 保存　Ctrl+D 复制　Del 删除",
		"Shift+拖动 上下调高度（墙挂、吊顶的灯也能改）　拖 X / Y / Z 箭头沿轴移动",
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
		_pointer_in_vp = true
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
		var mp := (ev as InputEventMouseMotion).position
		_hover = picker.pick(mp)
		var ax := axis_at(mp) if tool != null and tool.id == "select" else ""
		if ax != axis_hover:
			axis_hover = ax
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
	if k == null:
		return
	# flying keys belong to the camera while the pointer is over the view (Space would otherwise
	# press whichever button last had focus)
	if k.keycode in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_Q, KEY_E, KEY_C, KEY_SPACE] and not k.ctrl_pressed and not k.meta_pressed and _can_fly():
		get_viewport().set_input_as_handled()
		return
	if not k.pressed or k.echo or k.keycode != KEY_TAB:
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
			else:
				toggle_render()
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
			step_layer(1)
		KEY_PAGEDOWN:
			step_layer(-1)
		KEY_BRACKETLEFT, KEY_BRACKETRIGHT:
			if not ctrl:
				set_brightness(preview.brightness + (0.5 if k.keycode == KEY_BRACKETRIGHT else -0.5))
		KEY_G:
			if not ctrl:
				show_grid = not show_grid
				toast("网格：%s" % ("开" if show_grid else "关"))
				redraw()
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
	if view_mode == "3d" and preview.grid and preview.cut == "full":
		var cl := preview.grid.layer_at_y(rig.eye.y - 0.3)
		if cl != preview.cur_layer:
			set_layer(cl)
	if rig.is_flying():
		_update_status()
	if show_grid and snap.grid_on and (tool.id == "place" or tool.id == "path"):
		_dirty_draw = true             # the fine grid follows the cursor
	# keep drag readouts and handles glued to the view
	if _dirty_draw or rig.is_dragging() or rig.is_flying():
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
		if not preview.is_layer_on(l):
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
	if show_ducts:
		_duct_lines()
	_console_links()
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
	var col := Color(EditorGizmo.COLD, 0.07)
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
	var fine := Color(EditorGizmo.COLD, 0.12)
	for i in range(-n, n + 1):
		gizmo.line(Vector3(cx + i * st, y, cz - n * st), Vector3(cx + i * st, y, cz + n * st), fine)
		gizmo.line(Vector3(cx - n * st, y, cz + i * st), Vector3(cx + n * st, y, cz + i * st), fine)


## Yellow dashes from the console to every door it opens, while the console or one of those
## doors is selected.
func _console_links() -> void:
	var con: Variant = doc.zone().get("console")
	if not con is Dictionary:
		return
	var targets := ZoneDefs.console_targets(doc.zone())
	var show := false
	for r: Dictionary in selection:
		show = show or r.k == "console" or (r.k == "door" and targets.has(r.id))
	if not show:
		return
	var a := EdObj.xform(doc, EdObj.ref("console", "console")).origin + Vector3(0, 1.2, 0)
	for t: String in targets:
		if t == "next_entry":
			continue
		var dref := EdObj.ref("door", t)
		if doc.get_obj(dref).is_empty():
			continue
		var b := EdObj.xform(doc, dref).origin + Vector3(0, 1.2, 0)
		gizmo.dashed(a, b, EditorGizmo.YEL, 0.3)
		gizmo.circle(b, 0.35, EditorGizmo.YEL, 16)


## Crawl ducts of the current deck seen through the walls: a tube outline per cell, joined to its
## neighbours, and each mouth with an arrow out through its grille. The selected duct's network is
## drawn brighter.
func _duct_lines() -> void:
	var g := preview.grid
	var l := preview.cur_layer
	var m: Array = doc.zone().layers[l].map
	var y := g.layer_y(l)
	var hi := {}
	for r: Dictionary in selection:
		if r.k == "cell" and int((r.id as String).get_slice(",", 0)) == l:
			for c: Vector2i in duct_network(l, Vector2i(int((r.id as String).get_slice(",", 1)), int((r.id as String).get_slice(",", 2)))):
				hi[c] = true
	var mouth_dir := {}
	for mo: Dictionary in preview.lay.mouths:
		if int(mo.l) == l:
			mouth_dir[mo.c] = mo.dir
	var w := ShipLayout.DUCT_W * 0.5
	var h := ShipLayout.DUCT_H
	for j in m.size():
		for i in (m[j] as String).length():
			var t := (m[j] as String)[i]
			if t != "v" and t != "@":
				continue
			var c := Vector2i(i, j)
			var p := g.center(l, c)
			var col := Color(EditorGizmo.COLD, 0.8 if hi.has(c) else 0.3)
			for yy: float in [y + 0.02, y + h]:
				gizmo.line(p + Vector3(-w, yy - p.y, -w), p + Vector3(w, yy - p.y, -w), col)
				gizmo.line(p + Vector3(w, yy - p.y, -w), p + Vector3(w, yy - p.y, w), col)
				gizmo.line(p + Vector3(w, yy - p.y, w), p + Vector3(-w, yy - p.y, w), col)
				gizmo.line(p + Vector3(-w, yy - p.y, w), p + Vector3(-w, yy - p.y, -w), col)
			for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				var n := c + d
				if n.y < m.size() and n.x < (m[n.y] as String).length() and (m[n.y] as String)[n.x] in ["v", "@"]:
					var a := p + Vector3(d.x, 0, d.y) * w
					var b := g.center(l, n) - Vector3(d.x, 0, d.y) * w
					a.y = y + h * 0.5
					b.y = a.y
					gizmo.line(a, b, col)
			if t == "@" and mouth_dir.has(c):
				var d3 := Vector3((mouth_dir[c] as Vector2i).x, 0, (mouth_dir[c] as Vector2i).y)
				var a2 := p + Vector3(0, h * 0.5 - (p.y - y), 0)
				var b2 := a2 + d3 * (ZoneDefs.S * 0.5 + 0.5)
				var mc := Color(EditorGizmo.YEL, 0.9 if hi.has(c) else 0.55)
				gizmo.line(a2, b2, mc)
				var side := Vector3(-d3.z, 0, d3.x) * 0.18
				gizmo.line(b2, b2 - d3 * 0.25 + side, mc)
				gizmo.line(b2, b2 - d3 * 0.25 - side, mc)
			elif t == "@":
				gizmo.circle(p + Vector3(0, h * 0.5 - (p.y - y), 0), 0.4, Color(EditorGizmo.RED, 0.8), 16)


## Every duct cell joined to c on deck l (c included when it is a duct).
func duct_network(l: int, c: Vector2i) -> Array:
	var m: Array = doc.zone().layers[l].map
	var out := []
	var seen := {}
	var stack := [c]
	while not stack.is_empty():
		var q: Vector2i = stack.pop_back()
		if seen.has(q) or q.y < 0 or q.y >= m.size() or q.x < 0 or q.x >= (m[q.y] as String).length():
			continue
		seen[q] = true
		if not (m[q.y] as String)[q.x] in ["v", "@"]:
			continue
		out.append(q)
		for d: Vector2i in ShipLayout.DIRS:
			stack.append(q + d)
	return out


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
