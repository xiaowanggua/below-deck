extends EdTool
## Draw runs point by point: pipes (with hangers up to the deckhead), cable trays, wall handrails,
## or the patrol route of the selected crew member. Click to add points, Enter or double-click to
## finish, Backspace removes the last point, Esc cancels.

const KINDS := [["管线", "pipe"], ["电缆桥架", "tray"], ["扶手", "rail"], ["巡逻路线（选中的船员）", "patrol"]]
const MATS := ["pipe_paint", "galv", "fabric", "paint_green", "paint_grey", "metal_rusty", "stainless"]

var kind := 0
var height := -0.3          ## pipes and trays: metres below the deckhead (negative) or above the floor
var radius := 0.06
var mat := 0
var pts: Array = []


func _init() -> void:
	id = "path"
	name = "画路径"
	icon = "path"
	key = KEY_P
	order = 11
	hint = "点击加点 · 回车或双击完成 · 退格删掉最后一点 · Esc 取消"


func deactivate() -> void:
	pts.clear()


func options(box: HBoxContainer) -> void:
	box.add_child(label("类型"))
	var names := []
	for k: Array in KINDS:
		names.append(k[0])
	box.add_child(choice(names, kind, func(i: int) -> void:
		kind = i
		pts.clear()
		ed.refresh_options(), 190))
	match KINDS[kind][1]:
		"pipe":
			box.add_child(label("半径"))
			box.add_child(spin(radius, 0.01, 0.8, 0.005, func(v: float) -> void: radius = v))
			box.add_child(label("材质"))
			box.add_child(choice(MATS, mat, func(i: int) -> void: mat = i, 110))
			box.add_child(label("离天花板"))
			box.add_child(spin(-height, 0.05, 3.0, 0.05, func(v: float) -> void: height = -v))
		"tray":
			box.add_child(label("离天花板"))
			box.add_child(spin(-height, 0.05, 3.0, 0.05, func(v: float) -> void: height = -v))
		"patrol":
			box.add_child(label("点会吸到格子中心；可以跨楼层（换层后继续点）"))


func _y() -> float:
	var g: ZoneGrid = ed.preview.grid
	var l: int = ed.preview.cur_layer
	match KINDS[kind][1]:
		"pipe", "tray": return g.layer_top(l) + height
		"rail": return g.layer_y(l) + 0.95
	return g.layer_y(l)


func _point(screen: Vector2) -> Variant:
	var g: ZoneGrid = ed.preview.grid
	var l: int = ed.preview.cur_layer
	var p: Variant = ed.rig.on_plane(screen, g.layer_y(l))
	if p == null:
		return null
	var q: Vector3 = p
	if KINDS[kind][1] == "patrol":
		return g.center(l, g.cell_of(q))
	if ed.snap.grid_on and not Input.is_key_pressed(KEY_CTRL):
		q.x = snappedf(q.x, minf(ed.snap.step, 0.25))
		q.z = snappedf(q.z, minf(ed.snap.step, 0.25))
	if not pts.is_empty() and Input.is_key_pressed(KEY_SHIFT):
		var last: Vector3 = pts[-1]
		if absf(q.x - last.x) > absf(q.z - last.z):
			q.z = last.z
		else:
			q.x = last.x
	return Vector3(q.x, _y(), q.z)


func input(ev: InputEvent) -> bool:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and ev.pressed:
		var mb := ev as InputEventMouseButton
		if KINDS[kind][1] == "patrol" and _crew().is_empty():
			ed.toast("先选中一名船员，再画它的巡逻路线")
			return true
		var p: Variant = _point(mb.position)
		if p != null:
			pts.append(p)
		if mb.double_click:
			_finish()
		ed.redraw()
		return true
	if ev is InputEventMouseMotion and not pts.is_empty():
		ed.redraw()
		return false
	if ev is InputEventKey and ev.pressed:
		match (ev as InputEventKey).keycode:
			KEY_ENTER, KEY_KP_ENTER:
				_finish()
				return true
			KEY_BACKSPACE:
				if not pts.is_empty():
					pts.pop_back()
					ed.redraw()
				return true
			KEY_ESCAPE:
				if not pts.is_empty():
					pts.clear()
					ed.redraw()
					return true
	return false


func _crew() -> Dictionary:
	for r: Dictionary in ed.selection:
		if r.k == "crew":
			return r
	return {}


func _finish() -> void:
	var clean := []
	for p: Vector3 in pts:
		if clean.is_empty() or (clean[-1] as Vector3).distance_to(p) > 0.05:
			clean.append(p)
	pts.clear()
	if clean.size() < 2 and KINDS[kind][1] != "patrol":
		ed.redraw()
		return
	var l: int = ed.preview.cur_layer
	var g: ZoneGrid = ed.preview.grid
	match KINDS[kind][1]:
		"pipe":
			ed.doc.begin("画管线")
			var o: Vector3 = clean[0]
			var rel := []
			for q: Vector3 in clean:
				rel.append([q.x - o.x, q.y - o.y, q.z - o.z])
			var r = ed.ops.add_item("pipe_run", o, 0.0, l, {pts = rel, r = radius, mat = MATS[mat], ceil = g.layer_top(l) - o.y})
			ed.doc.commit({items = [r.id]})
			ed.select([r])
		"tray":
			ed.doc.begin("画电缆桥架")
			var made := []
			for i in clean.size() - 1:
				var a: Vector3 = clean[i]
				var c: Vector3 = clean[i + 1]
				var r2 = ed.ops.add_item("cable_tray", a, 0.0, l, {c = [c.x - a.x, c.y - a.y, c.z - a.z], straps = g.layer_top(l) - a.y})
				made.append(r2)
			ed.doc.commit({items_all = true})
			ed.select(made)
		"rail":
			ed.doc.begin("画扶手")
			var made2 := []
			for i in clean.size() - 1:
				var a2: Vector3 = clean[i]
				var c2: Vector3 = clean[i + 1]
				var f := g.nearest_face(l, (a2 + c2) * 0.5, 1.0)
				var out: Vector3 = -(f.n as Vector3) if not f.is_empty() else Vector3.BACK
				made2.append(ed.ops.add_item("handrail", a2, 0.0, l, {e = [c2.x - a2.x, c2.y - a2.y, c2.z - a2.z], out = [out.x, out.y, out.z]}))
			ed.doc.commit({items_all = true})
			ed.select(made2)
		"patrol":
			var cr := _crew()
			var c3: Dictionary = ed.doc.get_obj(cr)
			ed.doc.begin("巡逻路线")
			var route := []
			for q2: Vector3 in clean:
				var cl := g.cell_of(q2)
				var ql := g.layer_at_y(q2.y + 0.1)
				route.append(cl if ql == int(c3.l) else Vector3i(cl.x, cl.y, ql))
			c3.patrol = route
			ed.doc.commit({crew = true})
	ed.redraw()


func draw_gizmo(g: EditorGizmo) -> void:
	if pts.is_empty():
		return
	var all := pts.duplicate()
	var p: Variant = _point(mouse())
	if p != null:
		all.append(p)
	for i in all.size() - 1:
		g.line(all[i], all[i + 1], EditorGizmo.YEL)
	for q: Vector3 in pts:
		g.circle(q, 0.12, EditorGizmo.YEL, 12)
