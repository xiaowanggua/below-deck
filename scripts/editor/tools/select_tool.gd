extends EdTool
## Select, move and resize. Click picks (Shift adds or removes), dragging moves the selection with
## snapping (items resting on a moved item come along), dragging a yellow handle resizes, dragging a
## room's edge handle stretches the room a cell at a time, dragging from empty space box-selects.

var _drag := {}


func _init() -> void:
	id = "select"
	name = "选择 / 移动"
	icon = "select"
	key = KEY_V
	order = 0
	hint = "点击选择 · Shift 多选 · 拖动移动 · 拖 X/Y/Z 箭头沿轴移动 · Shift+拖动 上下调高度 · 拖黄色手柄改尺寸 · Ctrl 暂停吸附 · Del 删除 · Ctrl+D 复制"


func deactivate() -> void:
	_drag = {}
	ed.axis_hover = ""


func input(ev: InputEvent) -> bool:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := ev as InputEventMouseButton
		if mb.pressed:
			_press(mb)
		else:
			_release(mb)
		return true
	if ev is InputEventMouseMotion and not _drag.is_empty():
		_motion()
		return true
	if ev is InputEventKey and ev.pressed:
		var k := ev as InputEventKey
		if k.keycode == KEY_ESCAPE and _drag.get("mode", "") in ["axis", "move", "handle", "room", "waypoint"]:
			ed.doc.cancel()
			_drag = {}
			ed.readout = {}
			ed.snap.guides.clear()
			ed.axis_hover = ""
			ed.redraw()
			return true
		return _key(k)
	return false


func _press(mb: InputEventMouseButton) -> void:
	var h: Dictionary = ed.handle_at(mb.position)
	if not h.is_empty():
		_start_handle(h)
		return
	# Shift drags are for height; the move arrows only answer plain drags
	var ax: String = "" if mb.shift_pressed else ed.axis_at(mb.position)
	if ax != "":
		_start_axis(ax, mb.position)
		return
	var hit: Dictionary = ed.picker.pick(mb.position)
	var r: Dictionary = hit.get("ref", {})
	if r.is_empty() or r.k in ["room", "cell"]:
		_drag = {mode = "pending_space", start = mb.position, hit = hit, shift = mb.shift_pressed}
		return
	if mb.shift_pressed:
		if ed.is_selected(r):
			_drag = {mode = "pending_move", start = mb.position, hit = hit, shift = true}
		else:
			ed.toggle_select(r)
		return
	if not ed.is_selected(r):
		ed.select([r])
	_drag = {mode = "pending_move", start = mb.position, hit = hit}


func _motion() -> void:
	var m := mouse()
	match _drag.mode:
		"pending_move":
			if m.distance_to(_drag.start) > 4.0:
				_start_move()
		"pending_space":
			if m.distance_to(_drag.start) > 4.0:
				_drag.mode = "box"
		"move":
			_update_move()
		"axis":
			_update_axis()
		"handle":
			_update_handle()
		"room":
			_update_room()
		"waypoint":
			_update_waypoint()
	ed.redraw()


func _release(_mb: InputEventMouseButton) -> void:
	match _drag.get("mode", ""):
		"pending_space":
			var r: Dictionary = (_drag.hit as Dictionary).get("ref", {})
			if r.is_empty():
				ed.select([])
			elif _drag.shift:
				ed.toggle_select(r)
			else:
				ed.select([r])
		"pending_move":
			if _drag.get("shift", false) and not (_drag.hit as Dictionary).is_empty():
				ed.toggle_select((_drag.hit as Dictionary).ref)      # a Shift click without dragging
		"box":
			_finish_box()
		"move", "axis", "handle", "room", "waypoint":
			ed.doc.commit(_drag.get("what", {all = true}))
			ed.axis_hover = ""
			ed.snap.guides.clear()
			ed.readout = {}
	_drag = {}
	ed.redraw()


# ------------------------------------------------------------------ moving

func _start_move() -> void:
	var refs: Array = ed.ops.with_children(ed.selection)
	var anchor: Dictionary = (_drag.hit as Dictionary).ref
	var a0: Vector3 = ed.ops.anchor_of(anchor)
	var hit_p: Vector3 = (_drag.hit as Dictionary).get("point", a0)
	ed.doc.begin("移动 %s" % EdObj.label(ed.doc, anchor))
	_drag.mode = "move"
	_drag.refs = refs
	_drag.anchor = anchor
	_drag.origs = ed.ops.snapshot(refs)
	_drag.plane_y = a0.y
	_drag.y0 = a0.y
	var p0: Variant = ed.rig.on_plane(_drag.start, a0.y)
	_drag.offset = a0 - (p0 if p0 != null else hit_p)
	var what := {}
	for r: Dictionary in refs:
		match r.k:
			"item": what.items = (what.get("items", []) as Array) + [r.id]
			"crew": what.crew = true
			"spawn", "exit": what.markers = true
			_: what.structure = true
	_drag.what = what


## Starts dragging one of the X / Y / Z arrows of the move gizmo.
func _start_axis(ax: String, at: Vector2) -> void:
	var refs: Array = ed.ops.with_children(ed.selection)
	var anchor: Dictionary = ed.selection[0]
	var a0: Vector3 = ed.ops.anchor_of(anchor)
	var what := {}
	for r: Dictionary in refs:
		match r.k:
			"item": what.items = (what.get("items", []) as Array) + [r.id]
			"crew": what.crew = true
			"spawn", "exit": what.markers = true
			_: what.structure = true
	var seg: Dictionary = ed.axis_segment(ax, a0)
	if seg.is_empty():
		return
	var px: float = maxf((seg.b as Vector2).distance_to(seg.a as Vector2), 4.0)
	var dist: float = ed.rig.cam.global_position.distance_to(a0)
	ed.doc.begin("沿 %s 轴移动" % ax.to_upper())
	_drag = {mode = "axis", axis = ax, start = at, a0 = a0, anchor = anchor, refs = refs,
		origs = ed.ops.snapshot(refs), what = what,
		px_dir = ((seg.b as Vector2) - (seg.a as Vector2)) / px,
		wpp = minf(ed.gizmo_len() / px, dist * 0.01)}
	ed.axis_hover = ax
	ed.readout = {text = "%s  0.00 m" % ax.to_upper(), at = a0}


func _update_axis() -> void:
	ed.snap.suspended = Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_META)
	var ax: String = _drag.axis
	var dir3 := MapEditor.axis_vector(ax)
	var delta: float = (mouse() - (_drag.start as Vector2)).dot(_drag.px_dir as Vector2) * float(_drag.wpp)
	var a0: Vector3 = _drag.a0
	if not ed.snap.suspended:
		var step: float = ed.snap.step if ed.snap.grid_on else 0.05
		var base := a0.dot(dir3) + delta
		delta = snappedf(base, step) - a0.dot(dir3)
	var target: Vector3 = a0 + dir3 * delta
	ed.ops.move_group(_drag.refs, _drag.origs, _drag.anchor, target)
	ed.live_update(_drag.what)
	ed.readout = {text = "%s  %+.2f m" % [ax.to_upper(), delta], at = target}


func _update_move() -> void:
	ed.snap.suspended = Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_META)
	var p: Variant = ed.rig.on_plane(mouse(), _drag.plane_y)
	if p == null:
		return
	var target: Vector3 = (p as Vector3) + _drag.offset
	var anchor: Dictionary = _drag.anchor
	var yaw := NAN
	if anchor.k == "item":
		var it = ed.doc.get_obj(anchor) as Dictionary
		var t := ItemTypes.get_type(it.get("type", ""))
		var orig: Dictionary = _drag.origs[EdOps._key(anchor)]
		var box := EdObj.local_box(ed.doc, anchor, ed.preview.item_box(anchor.id))
		var exclude := []
		for r: Dictionary in _drag.refs:
			if r.k == "item":
				exclude.append(r.id)
		target.y = (orig.pos as Vector3).y
		var sn: Dictionary = ed.snap.item(target, float(orig.get("yaw", 0.0)), box, int(it.get("layer", 0)), t.mount if t else "floor", exclude)
		target = sn.pos
		# Shift + drag lifts or lowers the selection, whatever its mount
		if Input.is_key_pressed(KEY_SHIFT):
			var rise: float = (_drag.start.y - mouse().y) * 0.012
			var y := float(_drag.y0) + rise
			y = snappedf(y, 0.01 if ed.snap.suspended else (ed.snap.step if ed.snap.grid_on else 0.05))
			target.y = y
		if t and t.mount == "wall" and (_drag.refs as Array).size() == 1:
			yaw = sn.yaw
	elif anchor.k in ["crew", "spawn"]:
		if ed.snap.grid_on and not ed.snap.suspended:
			target.x = snappedf(target.x, minf(ed.snap.step, 0.25))
			target.z = snappedf(target.z, minf(ed.snap.step, 0.25))
	ed.ops.move_group(_drag.refs, _drag.origs, anchor, target, yaw)
	ed.live_update(_drag.what)
	var a = ed.ops.anchor_of(anchor)
	var txt := "%.2f, %.2f" % [a.x, a.z]
	if Input.is_key_pressed(KEY_SHIFT):
		txt += "  高 %.2f" % a.y
	ed.readout = {text = txt + ("  " + ed.snap.note if ed.snap.note != "" else ""), at = a}


# ------------------------------------------------------------------ handles

func _start_handle(h: Dictionary) -> void:
	match h.kind:
		"size":
			var r: Dictionary = h.ref
			var it: Dictionary = ed.doc.get_obj(r)
			ed.doc.begin("调整 %s 尺寸" % EdObj.label(ed.doc, r))
			_drag = {mode = "handle", h = h, orig = it.duplicate(true), what = {items = [r.id]}}
		"room":
			var key: String = h.key
			ed.doc.begin("拉伸 %s" % EdObj.label(ed.doc, EdObj.ref("room", key)))
			var l := int(key.get_slice(":", 0))
			_drag = {mode = "room", h = h, start_map = (ed.doc.zone().layers[l].map as Array).duplicate(),
				items = ed.ops.items_on_wall(key, h.side), what = {structure = true, items_all = true}, last = -999}
		"stairs":
			ed.doc.begin("调整楼梯")
			_drag = {mode = "handle", h = h, orig = ed.doc.get_obj(h.ref).duplicate(true), what = {structure = true}}
		"waypoint":
			ed.doc.begin("移动巡逻点")
			_drag = {mode = "waypoint", h = h, what = {crew = true}}


func _update_handle() -> void:
	var h: Dictionary = _drag.h
	var r: Dictionary = h.ref
	var orig: Dictionary = _drag.orig
	var xf := EdObj.xform(ed.doc, r)
	var hp: Vector3 = h.pos
	var p: Variant
	if h.axis == "y":
		var cam_f: Vector3 = ed.rig.cam.global_basis.z
		var n := Vector3(cam_f.x, 0, cam_f.z).normalized()
		if n == Vector3.ZERO:
			n = Vector3.BACK
		var r2: Array = ed.rig.ray(mouse())
		p = Plane(n, hp).intersects_ray(r2[0], r2[1])
	else:
		p = ed.rig.on_plane(mouse(), hp.y)
	if p == null:
		return
	var local: Vector3 = xf.affine_inverse() * (p as Vector3)
	if r.k == "stairs":
		var st: Dictionary = ed.doc.get_obj(r)
		if h.axis == "z":
			st.len = clampi(roundi(local.z / ZoneDefs.S), 1, 8)
			ed.readout = {text = "长 %d 格" % st.len, at = p}
		else:
			st.w = clampf(snappedf(absf(local.x) * 2.0 - 0.2, 0.1), 0.6, 1.8)
			ed.readout = {text = "宽 %.1f m" % st.w, at = p}
		ed.live_update(_drag.what)
		return
	var it: Dictionary = ed.doc.get_obj(r)
	var t := ItemTypes.get_type(it.type)
	var p0 := ItemTypes.params_of(orig)
	var box0 := t.local_box(p0)
	var sign_: float = h.sign
	var axis: String = h.axis
	var length: float
	var fixed: float
	match axis:
		"x":
			fixed = box0.position.x if sign_ > 0 else box0.end.x
			length = absf(local.x - fixed)
		"z":
			fixed = box0.position.z if sign_ > 0 else box0.end.z
			length = absf(local.z - fixed)
		_:
			fixed = box0.position.y
			length = local.y - fixed
	if not ed.snap.suspended and ed.snap.grid_on:
		length = snappedf(length, minf(ed.snap.step, 0.1) if axis != "y" else 0.05)
	var np := p0.duplicate(true)
	if not t.set_from_handle(np, axis, maxf(length, 0.05)):
		return
	var box1 := t.local_box(np)
	# keep the opposite face where it was
	var shift := Vector3.ZERO
	match axis:
		"x": shift.x = (box1.size.x - box0.size.x) * 0.5 * sign_
		"z": shift.z = (box1.size.z - box0.size.z) * 0.5 * sign_
		"y":
			if t.center:
				shift.y = (box1.size.y - box0.size.y) * 0.5
	var changed := {}
	for k in np:
		if str(np[k]) != str(t.params.get(k)):
			changed[k] = np[k]
	var keep: Dictionary = (orig.get("p", {}) as Dictionary).duplicate(true)
	keep.merge(changed, true)
	it.p = keep
	it.pos = (orig.pos as Vector3) + Basis(Vector3.UP, deg_to_rad(float(orig.get("yaw", 0.0)))) * shift
	ed.live_update(_drag.what)
	var lab: String = {"x": "宽", "y": "高", "z": "深"}.get(axis, "")
	ed.readout = {text = "%s %.2f m" % [lab, (box1.size.x if axis == "x" else (box1.size.y if axis == "y" else box1.size.z))], at = p}


func _update_room() -> void:
	var h: Dictionary = _drag.h
	var key: String = h.key
	var l := int(key.get_slice(":", 0))
	var p: Variant = ed.rig.on_plane(mouse(), ed.preview.grid.layer_y(l))
	if p == null:
		return
	var z = ed.doc.zone()
	var edge := 0
	match h.side:
		"e", "w": edge = roundi(((p as Vector3).x - ZoneDefs.X0) / ZoneDefs.S)
		_: edge = roundi(((p as Vector3).z - ZoneDefs.Z0) / ZoneDefs.S) - int(z.row0)
	if edge == _drag.last:
		return
	_drag.last = edge
	ed.ops.resize_room(key, h.side, edge, _drag.start_map, _drag.items)
	ed.live_update({structure = true, items_all = true})
	var bb := EdObj.room_bounds(ed.doc, key)
	ed.readout = {text = "%d × %d 格 · %.0f × %.0f m" % [roundi((bb.size.x + 0.24) / 2.0), roundi((bb.size.z + 0.24) / 2.0), bb.size.x + 0.24, bb.size.z + 0.24], at = p}


func _update_waypoint() -> void:
	var h: Dictionary = _drag.h
	var c: Dictionary = ed.doc.get_obj(h.ref)
	if c.is_empty():
		return
	var pts: Array = c.patrol
	var i: int = h.index
	var q: Variant = pts[i]
	var l := int(q.z) if q is Vector3i else int(c.get("patrol_layer", c.l))
	var p: Variant = ed.rig.on_plane(mouse(), ed.preview.grid.layer_y(l))
	if p == null:
		return
	var cell = ed.preview.grid.cell_of(p)
	pts[i] = Vector3i(cell.x, cell.y, l) if q is Vector3i else cell
	ed.live_update({crew = true})
	ed.readout = {text = "巡逻点 %d · 格 (%d, %d)" % [i + 1, cell.x, cell.y + int(ed.doc.zone().row0)], at = p}


# ------------------------------------------------------------------ box select

func _finish_box() -> void:
	var a: Vector2 = _drag.start
	var b := mouse()
	var rect := Rect2(a, Vector2.ZERO).expand(b)
	var picked := []
	for r: Dictionary in ed.picker.candidates():
		var p := EdObj.xform(ed.doc, r).origin
		if ed.rig.behind(p):
			continue
		if rect.has_point(ed.rig.unproject(p)):
			picked.append(r)
	if _drag.shift:
		for r2: Dictionary in picked:
			if not ed.is_selected(r2):
				ed.selection.append(r2)
		ed.select(ed.selection)
	else:
		ed.select(picked)


func draw_overlay(o: Control) -> void:
	if _drag.get("mode", "") == "box":
		var rect := Rect2(_drag.start, Vector2.ZERO).expand(mouse())
		o.draw_rect(rect, Color(EdTheme.SAFETY, 0.08))
		o.draw_rect(rect, Color(EdTheme.SAFETY, 0.8), false, 1.0)


func draw_gizmo(g: EditorGizmo) -> void:
	for gl: Array in ed.snap.guides:
		g.dashed(gl[0], gl[1], EditorGizmo.YEL, 0.2)


# ------------------------------------------------------------------ keys

func _key(k: InputEventKey) -> bool:
	if ed.selection.is_empty():
		return false
	var d := Vector3.ZERO
	var step: float = 0.1 if k.alt_pressed else ed.snap.step
	match k.keycode:
		KEY_LEFT: d.x = -step
		KEY_RIGHT: d.x = step
		KEY_UP: d.z = -step
		KEY_DOWN: d.z = step
		_: return false
	var refs: Array = ed.ops.with_children(ed.selection)
	ed.doc.begin("微调位置")
	var origs: Dictionary = ed.ops.snapshot(refs)
	var anchor: Dictionary = refs[0]
	ed.ops.move_group(refs, origs, anchor, (origs[EdOps._key(anchor)]._anchor as Vector3) + d)
	ed.doc.commit({all = true})
	return true
