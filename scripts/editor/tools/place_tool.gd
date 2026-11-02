extends EdTool
## Places what was picked in the asset or prefab panel: items (a live preview follows the cursor
## and snaps like a move), crew, doors / windows (onto the nearest wall), stairs, the console,
## the spawn point, the exit and whole prefabs. R turns it, Shift keeps placing, Esc stops.

var what := {}               ## {kind = item|crew|door|window|stairs|console|entry|spawn|exit|prefab, ...}
var yaw := 0.0
var _ghost: Node3D
var _at := {}                ## last snapped placement {pos, yaw, valid}


func _init() -> void:
	id = "place"
	name = "放置"
	icon = "select"
	on_toolbar = false
	hint = "点击放下 · R 旋转 90° · Shift 连续放 · Esc 取消"


func activate() -> void:
	_make_ghost()


func deactivate() -> void:
	if _ghost:
		_ghost.queue_free()
		_ghost = null
	_at = {}


func set_what(w: Dictionary) -> void:
	what = w
	yaw = 0.0
	if _ghost:
		_ghost.queue_free()
		_ghost = null
	_make_ghost()


func _make_ghost() -> void:
	if what.get("kind", "") == "item":
		_ghost = ed.preview.build_ghost(what.type, what.get("p", {}))
	elif what.get("kind", "") == "prefab":
		_ghost = ed.preview.build_prefab_ghost(what.data)


func input(ev: InputEvent) -> bool:
	if ev is InputEventMouseMotion:
		_update(mouse())
		ed.redraw()
		return false
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and ev.pressed:
		_update((ev as InputEventMouseButton).position)
		if _at.get("valid", false):
			_place()
			if not (ev as InputEventMouseButton).shift_pressed:
				ed.set_tool("select")
		return true
	if ev is InputEventKey and ev.pressed:
		match (ev as InputEventKey).keycode:
			KEY_R:
				yaw = wrapf(yaw + (15.0 if (ev as InputEventKey).shift_pressed else 90.0), -180.0, 180.0)
				_update(mouse())
				ed.redraw()
				return true
			KEY_ESCAPE:
				ed.set_tool("select")
				return true
	return false


func _update(screen: Vector2) -> void:
	var g: ZoneGrid = ed.preview.grid
	var l: int = ed.preview.cur_layer
	var p: Variant = ed.rig.on_plane(screen, g.layer_y(l))
	if p == null:
		_at = {}
		return
	var q: Vector3 = p
	match what.get("kind", ""):
		"item", "prefab":
			var t := ItemTypes.get_type(what.get("type", "")) if what.kind == "item" else null
			var box := t.local_box(ItemTypes.params_of({type = what.type, p = what.get("p", {})})) if t else AABB(Vector3(-0.5, 0, -0.5), Vector3(1, 1, 1))
			if box.size == Vector3.ZERO and _ghost:
				box = ShipBuilder._aabb_of(_ghost)
			var mount := t.mount if t else "floor"
			if mount == "ceiling" and ed.snap.mount_on:
				q.y = g.layer_top(l) - 0.02
			elif mount == "wall" and t and t.center and ed.snap.mount_on:
				q.y = g.layer_y(l) + 1.5
			var sn: Dictionary = ed.snap.item(q, yaw, box, l, mount, [])
			_at = {pos = sn.pos, yaw = sn.yaw, valid = true}
			if _ghost:
				_ghost.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(sn.yaw)), sn.pos)
		"door", "window", "console", "entry":
			var e := g.nearest_edge(l, q, 1.5)
			if e.is_empty():
				_at = {valid = false}
				return
			_at = {pos = e.mid, edge = e, valid = true}
		"stairs":
			if l + 1 >= (ed.doc.zone().layers as Array).size():
				_at = {valid = false, why = "最上层不能放楼梯"}
				return
			_at = {pos = g.center(l, g.cell_of(q)), cell = g.cell_of(q), valid = true}
		"crew", "spawn":
			if ed.snap.grid_on:
				q.x = snappedf(q.x, 0.25)
				q.z = snappedf(q.z, 0.25)
			_at = {pos = q, valid = true}
		"exit":
			_at = {pos = g.center(l, g.cell_of(q)), valid = true}


func _place() -> void:
	var g: ZoneGrid = ed.preview.grid
	var l: int = ed.preview.cur_layer
	var z: Dictionary = ed.doc.zone()
	var made := []
	match what.kind:
		"item":
			ed.doc.begin("放置 %s" % ItemTypes.get_type(what.type).name)
			made.append(ed.ops.add_item(what.type, _at.pos, _at.yaw, l, what.get("p", {})))
			ed.doc.commit({items = [made[0].id]})
		"prefab":
			ed.doc.begin("放置预制件 %s" % what.data.get("name", ""))
			made = ed.prefabs.place(what.data, _at.pos, _at.yaw, l)
			ed.doc.commit({items_all = true, crew = true})
		"crew":
			ed.doc.begin("放置船员")
			var c := g.cell_of(_at.pos)
			var cc := g.center(l, c)
			var cr := {id = ed.doc.new_id("c"), l = l, c = c, off = Vector2((_at.pos as Vector3).x - cc.x, (_at.pos as Vector3).z - cc.z),
				yaw = yaw, model = what.get("model", "deckhand"), anim = what.get("anim", "Idle_Loop"), patrol = []}
			z.crew.append(cr)
			made.append(EdObj.ref("crew", cr.id))
			ed.doc.commit({crew = true})
		"door", "window":
			ed.doc.begin("放置%s" % ("门" if what.kind == "door" else "窗"))
			var e: Dictionary = _at.edge
			var o := {id = ed.doc.new_id("d" if what.kind == "door" else "w"), l = l, cell = e.c, dir = e.d}
			if what.kind == "door":
				for k: String in ["style", "state", "needs_hands", "lamp", "h", "sill", "leaf"]:
					if what.has(k):
						o[k] = what[k]
				o.w = 1.0
				var t := g.ch(l, e.c)
				var u := g.ch(l, e.c + e.d)
				if not ShipLayout.is_room(t) and ShipLayout.is_room(u):
					o.cell = e.c + e.d
					o.dir = -(e.d as Vector2i)
				z.doors.append(o)
			else:
				o.kind = what.get("window_kind", "rect")
				z.windows.append(o)
			made.append(EdObj.ref(what.kind, o.id))
			ed.doc.commit({structure = true})
		"console", "entry":
			ed.doc.begin("放置%s" % EdObj.KIND_NAMES[what.kind])
			var e2: Dictionary = _at.edge
			z[what.kind] = {l = l, cell = e2.c, dir = e2.d}
			made.append(EdObj.ref(what.kind, what.kind))
			ed.doc.commit({structure = true})
		"stairs":
			ed.doc.begin("放置楼梯")
			var d := Vector2i(0, 1)
			for i in wrapi(roundi(yaw / 90.0), 0, 4):
				d = Vector2i(d.y, -d.x)
			var st := {id = ed.doc.new_id("s"), l = l, cell = _at.cell, dir = d, len = 3, w = 1.2}
			z.stairs.append(st)
			made.append(EdObj.ref("stairs", st.id))
			ed.doc.commit({structure = true})
		"spawn":
			ed.doc.begin("设置出生点")
			var c2 := g.cell_of(_at.pos)
			var cc2 := g.center(l, c2)
			z.spawn = {l = l, cell = c2, yaw = yaw, off = Vector2((_at.pos as Vector3).x - cc2.x, (_at.pos as Vector3).z - cc2.z)}
			made.append(EdObj.ref("spawn", "spawn"))
			ed.doc.commit({markers = true})
		"exit":
			ed.doc.begin("设置出口")
			z.exit = {l = l, cell = g.cell_of(_at.pos)}
			made.append(EdObj.ref("exit", "exit"))
			ed.doc.commit({markers = true})
	ed.select(made)


func draw_gizmo(g: EditorGizmo) -> void:
	if not _at.get("valid", false):
		return
	var p: Vector3 = _at.pos
	match what.get("kind", ""):
		"door", "window", "console", "entry":
			var e: Dictionary = _at.edge
			var along := Vector3(1, 0, 0) if e.along_x else Vector3(0, 0, 1)
			var h := 2.1 if what.kind != "window" else 1.8
			var w := 0.55
			var y0 := p.y if what.kind != "window" else p.y + 1.05
			g.line(p + along * -w + Vector3(0, y0 - p.y, 0), p + along * w + Vector3(0, y0 - p.y, 0), EditorGizmo.YEL)
			g.line(p + along * -w + Vector3(0, h, 0), p + along * w + Vector3(0, h, 0), EditorGizmo.YEL)
			g.line(p + along * -w + Vector3(0, y0 - p.y, 0), p + along * -w + Vector3(0, h, 0), EditorGizmo.YEL)
			g.line(p + along * w + Vector3(0, y0 - p.y, 0), p + along * w + Vector3(0, h, 0), EditorGizmo.YEL)
		"stairs":
			var d := Vector2i(0, 1)
			for i in wrapi(roundi(yaw / 90.0), 0, 4):
				d = Vector2i(d.y, -d.x)
			var d3 := Vector3(d.x, 0, d.y)
			var b := p - d3 * ZoneDefs.S * 0.5
			g.line(b + Vector3(0, 0.05, 0), b + d3 * ZoneDefs.S * 3.0 + Vector3(0, 0.05, 0), EditorGizmo.YEL)
			g.circle(b + Vector3(0, 0.05, 0), 0.6, EditorGizmo.YEL, 16)
		"crew", "spawn", "exit":
			g.circle(p + Vector3(0, 0.05, 0), 0.4, EditorGizmo.YEL, 20)
			var f := Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(0, 0, -0.7)
			g.line(p + Vector3(0, 0.05, 0), p + f + Vector3(0, 0.05, 0), EditorGizmo.YEL)
