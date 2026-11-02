extends EdTool
## Rotate the selection about its centre by dragging round it (15° steps; Ctrl for free angles).
## Doors, windows and the console turn to face the other way in half turns, stairs in quarter turns.

var _drag := {}


func _init() -> void:
	id = "rotate"
	name = "旋转"
	icon = "rotate"
	key = KEY_R
	order = 1
	hint = "绕选中物体拖动旋转 · 15° 一档 · Ctrl 自由角度 · 门窗半圈翻转 · 楼梯四分之一圈"


func input(ev: InputEvent) -> bool:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := ev as InputEventMouseButton
		if mb.pressed:
			if ed.selection.is_empty():
				var hit: Dictionary = ed.picker.pick(mb.position)
				if not hit.is_empty():
					ed.select([hit.ref])
				return true
			var pivot := _pivot()
			var p: Variant = ed.rig.on_plane(mb.position, pivot.y)
			if p == null:
				return true
			var refs: Array = ed.ops.with_children(ed.selection)
			ed.doc.begin("旋转")
			_drag = {pivot = pivot, a0 = _angle(p, pivot), refs = refs, origs = ed.ops.snapshot(refs), last = 0.0}
		elif not _drag.is_empty():
			ed.doc.commit({all = true})
			_drag = {}
			ed.readout = {}
		return true
	if ev is InputEventMouseMotion and not _drag.is_empty():
		var p2: Variant = ed.rig.on_plane(mouse(), (_drag.pivot as Vector3).y)
		if p2 == null:
			return true
		var a := rad_to_deg(_angle(p2, _drag.pivot) - float(_drag.a0))
		ed.snap.suspended = Input.is_key_pressed(KEY_CTRL)
		a = ed.snap.snap_angle(a)
		if a != _drag.last:
			_drag.last = a
			_apply(a)
		ed.readout = {text = "%+.0f°" % -a, at = _drag.pivot}
		ed.redraw()
		return true
	return false


func _pivot() -> Vector3:
	var c := Vector3.ZERO
	for r: Dictionary in ed.selection:
		c += ed.ops.anchor_of(r)
	return c / maxf(ed.selection.size(), 1)


static func _angle(p: Vector3, pivot: Vector3) -> float:
	return atan2(p.x - pivot.x, p.z - pivot.z)


func _apply(a: float) -> void:
	var pivot: Vector3 = _drag.pivot
	var basis := Basis(Vector3.UP, deg_to_rad(a))
	var what := {}
	for r: Dictionary in _drag.refs:
		var orig: Dictionary = _drag.origs[EdOps._key(r)]
		var o: Dictionary = ed.doc.get_obj(r)
		match r.k:
			"item":
				o.pos = pivot + basis * ((orig.pos as Vector3) - pivot)
				o.yaw = wrapf(float(orig.get("yaw", 0.0)) + a, -180.0, 180.0)
				what.items = (what.get("items", []) as Array) + [r.id]
			"crew", "spawn":
				o.yaw = wrapf(float(orig.yaw) + a, -180.0, 180.0)
				what.crew = true
				what.markers = true
			"door", "window", "console", "entry":
				if absf(wrapf(a, -180.0, 180.0)) > 135.0:
					var d: Vector2i = orig.dir
					o.cell = (orig.cell as Vector2i) + d
					o.dir = -d
				else:
					o.cell = orig.cell
					o.dir = orig.dir
				what.structure = true
			"stairs":
				var q := wrapi(roundi(a / 90.0), 0, 4)
				var d2: Vector2i = orig.dir
				for i in q:
					d2 = Vector2i(d2.y, -d2.x)
				o.dir = d2
				what.structure = true
	ed.live_update(what)


func draw_gizmo(g: EditorGizmo) -> void:
	if ed.selection.is_empty():
		return
	var pivot: Vector3 = _drag.get("pivot", _pivot())
	var r := 1.2
	for s: Dictionary in ed.selection:
		var bb := EdObj.local_box(ed.doc, s, ed.preview.item_box(s.id) if s.k == "item" else AABB())
		r = maxf(r, bb.size.length() * 0.6 + 0.3)
	g.circle(pivot + Vector3(0, 0.05, 0), r, EditorGizmo.YEL)
