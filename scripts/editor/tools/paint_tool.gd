extends EdTool
## Paint the deck grid: drag a rectangle of cells on the current deck with the chosen brush. A room
## brush started inside a room extends that room, otherwise it makes a new room of the chosen type.
## Walls, floors and railings rebuild from the cells.

const BRUSHES := [["房间", "room"], ["走廊", "C"], ["大厅 / 楼梯井", "X"], ["机舱 / 货舱大空间", "K"], ["格栅步道", "."],
	["挑空（通到下层）", "O"], ["爬行管道", "v"], ["管道口", "@"], ["实心（擦除）", "#"]]

var brush := 0
var room_type := "store"
var _drag := {}


func _init() -> void:
	id = "paint"
	name = "画空间"
	icon = "room"
	key = KEY_B
	order = 10
	hint = "在当前层拖出矩形填格子 · 2 m 一格 · 房间画笔从已有房间开始画会扩展它"


func options(box: HBoxContainer) -> void:
	box.add_child(label("画笔"))
	var names := []
	for b: Array in BRUSHES:
		names.append(b[0])
	box.add_child(choice(names, brush, func(i: int) -> void:
		brush = i
		ed.refresh_options(), 170))
	if BRUSHES[brush][1] == "room":
		box.add_child(label("类型"))
		var ids: Array = RoomTypes.ids()
		var labels := []
		for i in ids:
			labels.append(RoomTypes.get_type(i).name)
		box.add_child(choice(labels, maxi(ids.find(room_type), 0), func(i: int) -> void: room_type = ids[i], 140))


func input(ev: InputEvent) -> bool:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := ev as InputEventMouseButton
		var c: Variant = _cell(mb.position)
		if mb.pressed and c != null:
			_drag = {a = c, b = c}
		elif not mb.pressed and not _drag.is_empty():
			_apply()
			_drag = {}
		ed.redraw()
		return true
	if ev is InputEventMouseMotion and not _drag.is_empty():
		var c2: Variant = _cell(mouse())
		if c2 != null:
			_drag.b = c2
		ed.redraw()
		return true
	return false


func _cell(screen: Vector2) -> Variant:
	var g: ZoneGrid = ed.preview.grid
	var l: int = ed.preview.cur_layer
	var p: Variant = ed.rig.on_plane(screen, g.layer_y(l))
	return g.cell_of(p) if p != null else null


func _apply() -> void:
	var a: Vector2i = _drag.a
	var b: Vector2i = _drag.b
	var l: int = ed.preview.cur_layer
	var z: Dictionary = ed.doc.zone()
	var m: Array = z.layers[l].map
	var cells := []
	for y in range(mini(a.y, b.y), maxi(a.y, b.y) + 1):
		for x in range(mini(a.x, b.x), maxi(a.x, b.x) + 1):
			if y >= 0 and y < m.size() and x >= 0 and x < (m[y] as String).length():
				cells.append(Vector2i(x, y))
	if cells.is_empty():
		return
	var t: String = BRUSHES[brush][1]
	ed.doc.begin("画%s" % BRUSHES[brush][0])
	var new_key := ""
	if t == "room":
		var start := (m[a.y] as String)[a.x] if a.y >= 0 and a.y < m.size() and a.x >= 0 and a.x < (m[a.y] as String).length() else "#"
		if ShipLayout.is_room(start):
			t = start
		else:
			t = ed.ops.free_letter(l)
			if t == "":
				ed.doc.cancel()
				ed.toast("这一层的房间字母用完了")
				return
			z.rooms["%d:%s" % [l, t]] = {type = room_type}
			new_key = "%d:%s" % [l, t]
		# a room brush never paints over other rooms or the open well
		cells = cells.filter(func(c: Vector2i) -> bool:
			var u: String = (m[c.y] as String)[c.x]
			return u == t or not (ShipLayout.is_room(u) or u == "O"))
	ed.ops.fill_cells(l, cells, t)
	ed.doc.commit({structure = true})
	if new_key != "":
		ed.select([EdObj.ref("room", new_key)])
		ed.toast("新建%s %d 格：从素材库拖一扇门到它的墙上" % [RoomTypes.get_type(room_type).name, cells.size()])


func draw_gizmo(g: EditorGizmo) -> void:
	var gr: ZoneGrid = ed.preview.grid
	var l: int = ed.preview.cur_layer
	var y := gr.layer_y(l) + 0.06
	var c: Variant = _cell(mouse())
	var a: Vector2i = _drag.get("a", c if c != null else Vector2i.ZERO)
	var b: Vector2i = _drag.get("b", a)
	if c == null and _drag.is_empty():
		return
	var mn := Vector2i(mini(a.x, b.x), mini(a.y, b.y))
	var mx := Vector2i(maxi(a.x, b.x), maxi(a.y, b.y))
	var p0 := gr.center(l, mn) - Vector3(ZoneDefs.S, 0, ZoneDefs.S) * 0.5
	var p1 := gr.center(l, mx) + Vector3(ZoneDefs.S, 0, ZoneDefs.S) * 0.5
	p0.y = y
	p1.y = y
	var col := EditorGizmo.RED if BRUSHES[brush][1] == "#" else EditorGizmo.YEL
	g.fan([p0, Vector3(p1.x, y, p0.z), p1, Vector3(p0.x, y, p1.z)], Color(col, 0.18))
	g.line(p0, Vector3(p1.x, y, p0.z), col)
	g.line(Vector3(p1.x, y, p0.z), p1, col)
	g.line(p1, Vector3(p0.x, y, p1.z), col)
	g.line(Vector3(p0.x, y, p1.z), p0, col)
	if not _drag.is_empty():
		ed.readout = {text = "%d × %d 格" % [mx.x - mn.x + 1, mx.y - mn.y + 1], at = p1}
