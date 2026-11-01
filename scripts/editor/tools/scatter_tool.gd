extends EdTool
## Scatter brush: each click throws `count` items of one type around the cursor, turned at random,
## kept apart and resting on whatever is below. The result is ordinary items you can then adjust.

var type := "barrel"
var count := 3
var radius := 1.2
var spin_yaw := true


func _init() -> void:
	id = "scatter"
	name = "散布笔刷"
	icon = "scatter"
	order = 12
	hint = "点击撒一把 · 每次一步撤销 · 撒完都是普通物件"


func options(box: HBoxContainer) -> void:
	box.add_child(label("物件"))
	var ids: Array = ItemTypes.ids().filter(func(i: String) -> bool:
		var t := ItemTypes.get_type(i)
		return t.mount in ["floor", "surface"] and not t.cat in ["机械", "管线"])
	var names := []
	for i in ids:
		names.append("%s · %s" % [ItemTypes.get_type(i).cat, ItemTypes.get_type(i).name])
	box.add_child(choice(names, maxi(ids.find(type), 0), func(i: int) -> void: type = ids[i], 180))
	box.add_child(label("数量"))
	box.add_child(spin(count, 1, 30, 1, func(v: float) -> void: count = int(v), 60))
	box.add_child(label("半径"))
	box.add_child(spin(radius, 0.2, 10.0, 0.1, func(v: float) -> void:
		radius = v
		ed.redraw(), 70))
	var cb := CheckBox.new()
	cb.text = "随机朝向"
	cb.button_pressed = spin_yaw
	cb.toggled.connect(func(v: bool) -> void: spin_yaw = v)
	box.add_child(cb)


func input(ev: InputEvent) -> bool:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and ev.pressed:
		_throw((ev as InputEventMouseButton).position)
		return true
	if ev is InputEventMouseMotion:
		ed.redraw()
	return false


func _throw(screen: Vector2) -> void:
	var l: int = ed.preview.cur_layer
	var y: float = ed.preview.grid.layer_y(l)
	var p: Variant = ed.rig.on_plane(screen, y)
	if p == null:
		return
	var t := ItemTypes.get_type(type)
	if t == null:
		return
	var bb := t.local_box(t.params)
	var rad := maxf(bb.size.x, bb.size.z) * 0.55 if bb.size != Vector3.ZERO else 0.35
	var placed: Array[Vector3] = []
	var made := []
	ed.doc.begin("散布 %s" % t.name)
	for i in count:
		for attempt in 12:
			var a := randf() * TAU
			var d := sqrt(randf()) * radius
			var q := (p as Vector3) + Vector3(cos(a) * d, 0, sin(a) * d)
			if placed.any(func(o: Vector3) -> bool: return o.distance_to(q) < rad * 2.0):
				continue
			var cell = ed.preview.grid.cell_of(q)
			if not ZoneDefs.walkable(ed.preview.grid.ch(l, cell)) or ed.preview.grid.ch(l, cell) == "O":
				continue
			var yaw := randf_range(-180.0, 180.0) if spin_yaw else 0.0
			var sn: Dictionary = ed.snap.item(Vector3(q.x, y, q.z), yaw, bb, l, t.mount, [])
			var pos: Vector3 = sn.pos
			pos.x = q.x
			pos.z = q.z
			made.append(ed.ops.add_item(type, pos, yaw, l))
			placed.append(q)
			break
	ed.doc.commit({items_all = true})
	ed.select(made)


func draw_gizmo(g: EditorGizmo) -> void:
	var l: int = ed.preview.cur_layer
	var p: Variant = ed.rig.on_plane(mouse(), ed.preview.grid.layer_y(l))
	if p != null:
		g.circle((p as Vector3) + Vector3(0, 0.05, 0), radius, EditorGizmo.COLD)
