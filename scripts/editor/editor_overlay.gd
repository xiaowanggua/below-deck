class_name EditorOverlay
extends Control
## 2D marks over the viewport: room names, the yellow handles, the drag readout, issue pins,
## patrol point numbers, and in 2D the grid rulers and the bow arrow.

var ed: Node


func _init(editor: Node) -> void:
	ed = editor
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _draw() -> void:
	var rig: CameraRig = ed.rig
	var pv: EditorPreview = ed.preview
	if pv.grid == null:
		return
	var doc: MapDoc = ed.doc
	var font := get_theme_default_font()
	var z := doc.zone()
	# room names on the current deck
	if ed.show_labels:
		for key: String in z.get("rooms", {}):
			if int(key.get_slice(":", 0)) != pv.cur_layer:
				continue
			var bb := EdObj.room_bounds(doc, key)
			if bb.size == Vector3.ZERO:
				continue
			var p := Vector3(bb.get_center().x, bb.position.y + 0.05, bb.get_center().z)
			if rig.behind(p):
				continue
			_tag(rig.unproject(p), EdObj.label(doc, EdObj.ref("room", key)), EdTheme.INK, Color(EdTheme.HULL, 0.72), font, 12)
	# issue pins
	for i: Dictionary in ed.issues:
		if int(i.get("layer", 0)) != pv.cur_layer:
			continue
		var at: Vector3 = i.at
		if at == Vector3.ZERO or rig.behind(at + Vector3(0, 1.2, 0)):
			continue
		var s := rig.unproject(at + Vector3(0, 1.2, 0))
		draw_circle(s, 8.0, EdTheme.ERR if i.sev == "err" else EdTheme.WARN)
		draw_string(font, s + Vector2(-2.5, 4.5), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, EdTheme.SAFETY_INK)
	# patrol numbers for the selected crew
	for r: Dictionary in ed.selection:
		if r.k != "crew":
			continue
		var c := doc.get_obj(r)
		var pts: Array = c.get("patrol", [])
		for k in pts.size():
			var q: Variant = pts[k]
			var ql := int(q.z) if q is Vector3i else int(c.l)
			var wp := ZoneDefs.cell_center(z, ql, Vector2i(q.x, q.y)) + Vector3(0, 0.05, 0)
			if not rig.behind(wp):
				draw_string(font, rig.unproject(wp) + Vector2(9, -7), str(k + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, EdTheme.SAFETY)
	# 3-axis move gizmo (select tool, one or more props / crew)
	var ga: Variant = ed.gizmo_anchor()
	if ga != null:
		for ax: String in ["x", "y", "z"]:
			var seg: Dictionary = ed.axis_segment(ax, ga)
			if seg.is_empty() or bool(seg.behind):
				continue
			var col: Color = EditorGizmo.AXIS_COL[ax]
			if String(ed.axis_hover) == ax:
				col = col.lightened(0.35)
			var a2: Vector2 = seg.a
			var b2: Vector2 = seg.b
			draw_line(a2, b2, col, 2.0, true)
			var dir2 := (b2 - a2).normalized()
			var nrm := Vector2(-dir2.y, dir2.x)
			draw_colored_polygon(PackedVector2Array([b2, b2 - dir2 * 12.0 + nrm * 5.5, b2 - dir2 * 12.0 - nrm * 5.5]), col)
			draw_string(font, b2 + dir2 * 12.0 + Vector2(-4, 4), ax.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col)
		draw_circle(rig.unproject(ga as Vector3), 3.0, Color(EdTheme.INK, 0.9))
	# handles
	var hover: Dictionary = ed.handle_at(ed.vp_mouse())
	for h: Dictionary in ed.handles:
		var hp: Vector3 = h.pos
		if rig.behind(hp):
			continue
		var s2 := rig.unproject(hp)
		var big: bool = not hover.is_empty() and hover.pos == hp
		if h.kind == "room":
			var w := 18.0 if big else 14.0
			var vertical: bool = h.side in ["e", "w"]
			var rr := Rect2(s2 - (Vector2(5, w) if vertical else Vector2(w, 5)), Vector2(10, w * 2) if vertical else Vector2(w * 2, 10))
			draw_rect(rr.grow(1.5), EdTheme.SAFETY_INK)
			draw_rect(rr, EdTheme.SAFETY)
		else:
			var sz := 12.0 if big else 9.0
			var rr2 := Rect2(s2 - Vector2(sz, sz) * 0.5, Vector2(sz, sz))
			draw_rect(rr2.grow(1.5), EdTheme.SAFETY_INK)
			draw_rect(rr2, EdTheme.SAFETY)
	# readout
	var ro: Dictionary = ed.readout
	if not ro.is_empty() and not rig.behind(ro.at):
		_tag(rig.unproject(ro.at) + Vector2(16, -18), ro.text, EdTheme.SAFETY_INK, EdTheme.SAFETY, font, 12, true)
	# the active tool's own marks
	(ed.tool as EdTool).draw_overlay(self)
	if ed.view_mode == "2d":
		_rulers(font)
	draw_string(EdTheme.mono_font, Vector2(size.x - 12, 18), ed.mode_text(), HORIZONTAL_ALIGNMENT_RIGHT, -1, 11, EdTheme.INK3)


func _tag(at: Vector2, text: String, fg: Color, bg: Color, font: Font, fs: int, left := false) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 14
	var r := Rect2(at - (Vector2(0, 11) if left else Vector2(w * 0.5, 11)), Vector2(w, 22))
	draw_style_box(EdTheme.box(bg, Color(0, 0, 0, 0), 4), r)
	draw_string(font, r.position + Vector2(7, 15.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, fg)


func _rulers(font: Font) -> void:
	var rig: CameraRig = ed.rig
	var pv: EditorPreview = ed.preview
	var z: Dictionary = ed.doc.zone()
	var l := pv.cur_layer
	draw_rect(Rect2(0, 0, size.x, 18), Color(EdTheme.HULL, 0.85))
	draw_rect(Rect2(0, 0, 26, size.y), Color(EdTheme.HULL, 0.85))
	var m: Array = z.layers[l].map
	var w := (m[0] as String).length() if not m.is_empty() else 16
	for c in w:
		var s := rig.unproject(pv.grid.center(l, Vector2i(c, 0)))
		if s.x > 26 and s.x < size.x:
			draw_string(EdTheme.mono_font, Vector2(s.x - 6, 13), str(c), HORIZONTAL_ALIGNMENT_CENTER, 12, 10, EdTheme.INK3)
	for r in m.size():
		var s2 := rig.unproject(pv.grid.center(l, Vector2i(0, r)))
		if s2.y > 18 and s2.y < size.y:
			draw_string(EdTheme.mono_font, Vector2(2, s2.y + 4), str(r + int(z.row0)), HORIZONTAL_ALIGNMENT_LEFT, 24, 10, EdTheme.INK3)
	_tag(Vector2(size.x * 0.5, 34), "▲ 船首", EdTheme.INK, Color(EdTheme.HULL, 0.75), font, 11)
