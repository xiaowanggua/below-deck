extends EdTool
## Array copy: repeats the selected items `count` times at a fixed spacing, along the first item's
## own axes (so a row of lockers follows its wall) or the world axes. Preview boxes show the copies.

var count := 3
var dx := 1.0
var dz := 0.0
var local_axes := true


func _init() -> void:
	id = "array"
	name = "阵列复制"
	icon = "array"
	order = 13
	hint = "先选物件，设好数量和间距，点“生成阵列”"


func options(box: HBoxContainer) -> void:
	box.add_child(label("数量"))
	box.add_child(spin(count, 2, 50, 1, func(v: float) -> void:
		count = int(v)
		ed.redraw(), 60))
	box.add_child(label("间距 X"))
	box.add_child(spin(dx, -20.0, 20.0, 0.05, func(v: float) -> void:
		dx = v
		ed.redraw()))
	box.add_child(label("Z"))
	box.add_child(spin(dz, -20.0, 20.0, 0.05, func(v: float) -> void:
		dz = v
		ed.redraw()))
	var cb := CheckBox.new()
	cb.text = "沿物件朝向"
	cb.button_pressed = local_axes
	cb.toggled.connect(func(v: bool) -> void:
		local_axes = v
		ed.redraw())
	box.add_child(cb)
	var go := Button.new()
	go.text = "生成阵列"
	go.theme_type_variation = &"SoftButton"
	go.pressed.connect(_apply)
	box.add_child(go)
	var fit := Button.new()
	fit.text = "间距=物件宽"
	fit.theme_type_variation = &"FlatButton"
	fit.pressed.connect(func() -> void:
		var it := _first()
		if not it.is_empty():
			var bb := EdObj.local_box(ed.doc, EdObj.ref("item", it.id), ed.preview.item_box(it.id))
			dx = snappedf(bb.size.x + 0.02, 0.01)
			dz = 0.0
			ed.refresh_options())
	box.add_child(fit)


func _first() -> Dictionary:
	for r: Dictionary in ed.selection:
		if r.k == "item":
			return ed.doc.get_obj(r)
	return {}


func _step() -> Vector3:
	var it := _first()
	var v := Vector3(dx, 0, dz)
	if local_axes and not it.is_empty():
		v = Basis(Vector3.UP, deg_to_rad(float(it.get("yaw", 0.0)))) * v
	return v


func _apply() -> void:
	var refs: Array = ed.selection.filter(func(r: Dictionary) -> bool: return r.k == "item")
	if refs.is_empty():
		ed.toast("先选中要复制的物件")
		return
	ed.doc.begin("阵列复制 ×%d" % count)
	var made := []
	for i in range(1, count):
		made.append_array(ed.ops.duplicate(refs, _step() * i))
	ed.doc.commit({items_all = true})
	ed.select(refs + made)


func draw_gizmo(g: EditorGizmo) -> void:
	for r: Dictionary in ed.selection:
		if r.k != "item":
			continue
		var it: Dictionary = ed.doc.get_obj(r)
		var bb := EdObj.local_box(ed.doc, r, ed.preview.item_box(r.id))
		for i in range(1, count):
			var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(float(it.get("yaw", 0.0)))), (it.pos as Vector3) + _step() * i)
			g.box(xf, bb, EditorGizmo.COLD)
