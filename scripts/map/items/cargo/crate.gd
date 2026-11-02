@tool
extends ItemType
## Wooden shipping crate: gapped planks, corner battens and a diagonal brace; open crates show a
## dark straw-filled inside. An optional stencil is painted on the front.


func _init() -> void:
	id = "crate"
	name = "木箱"
	cat = "货物"
	params = {w = 0.8, h = 0.55, d = 0.6, open = false, stencil = ""}
	ui = [["w", "宽", 0.4, 2.0, 0.05], ["h", "高", 0.2, 1.4, 0.05], ["d", "深", 0.3, 1.6, 0.05],
		["open", "打开"], ["stencil", "印字"]]
	box = ["w", "h", "d"]
	handles = [["w", "x"], ["h", "y"], ["d", "z"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	var w: float = p.w
	var h: float = p.h
	var d: float = p.d
	var t := 0.022
	k.push_at(pos, yaw)
	# corner battens
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.box(&"wood", Vector3(sx * (w * 0.5 - t * 0.7), h * 0.5, sz * (d * 0.5 - t * 0.7)),
				Vector3(t * 1.4, h, t * 1.4), Basis.IDENTITY, false)
	# bottom boards
	var nb := maxi(2, int((w - 0.08) / 0.17))
	for i in nb:
		var bx := -w * 0.5 + 0.06 + (i + 0.5) * (w - 0.12) / nb
		k.push_tint(Color(1, 1, 1).darkened(b.rf(0.0, 0.3)))
		k.box(&"wood", Vector3(bx, t * 0.55, 0), Vector3((w - 0.1) / nb - 0.012, t, d - 0.07), Basis.IDENTITY, false)
		k.pop_tint()
	# side planks: front/back along X, left/right along Z, with gaps
	var rows := maxi(2, int(h / 0.12))
	var ph := (h - 0.06) / rows - 0.012
	for r in rows:
		var py := 0.035 + ph * 0.5 + r * ((h - 0.06) / rows)
		k.push_tint(Color(1, 1, 1).darkened(b.rf(0.0, 0.22)))
		for sz: float in [-1.0, 1.0]:
			k.box(&"wood", Vector3(0, py, sz * (d * 0.5 - t * 0.5)), Vector3(w - 0.07, ph, t), Basis.IDENTITY, false)
		for sx: float in [-1.0, 1.0]:
			k.box(&"wood", Vector3(sx * (w * 0.5 - t * 0.5), py, 0), Vector3(t, ph, d - 0.07), Basis.IDENTITY, false)
		k.pop_tint()
	# top battens and diagonal braces
	for sz: float in [-1.0, 1.0]:
		k.box(&"wood", Vector3(0, h - 0.025, sz * (d * 0.5 - t * 0.9)), Vector3(w, 0.05, t * 1.3), Basis.IDENTITY, false)
	var blen := sqrt(pow(w - 0.08, 2.0) + pow(h - 0.1, 2.0))
	var bang := atan2(h - 0.1, w - 0.08)
	for sz: float in [-1.0, 1.0]:
		k.box(&"wood", Vector3(0, h * 0.5, sz * (d * 0.5 + t * 0.45)), Vector3(blen, 0.055, 0.016),
			Basis(Vector3.BACK, bang * sz), false)
	# lid or open interior
	if p.open:
		k.box(&"paint_black", Vector3(0, h * 0.45, 0), Vector3(w - 0.1, h * 0.8, d - 0.1), Basis.IDENTITY, false)
		if b.chance(0.55):
			k.push_tint(Color(0.42, 0.42, 0.38))
			k.box(&"fabric", Vector3(b.rf(-0.12, 0.12), h - 0.06, b.rf(-0.08, 0.08)), Vector3(w * 0.35, 0.08, d * 0.3),
				Basis(Vector3.UP, b.rf(-0.2, 0.2)), false)
			k.pop_tint()
	else:
		var nl := maxi(2, int(d / 0.17))
		for i in nl:
			var lz := -d * 0.5 + 0.06 + (i + 0.5) * (d - 0.12) / nl
			k.push_tint(Color(1, 1, 1).darkened(b.rf(0.0, 0.22)))
			k.box(&"wood", Vector3(0, h - t * 0.55, lz), Vector3(w - 0.07, t, (d - 0.1) / nl - 0.012), Basis.IDENTITY, false)
			k.pop_tint()
	k.col_box(Vector3(0, h * 0.5, 0), Vector3(w, h, d))
	k.pop()
	# painted stencil on the front face
	if str(p.stencil) != "" and b.dyn_root != null:
		var lab := Label3D.new()
		lab.text = str(p.stencil)
		lab.font_size = 64
		lab.pixel_size = 0.0026
		lab.modulate = Color(0.16, 0.13, 0.1)
		var bs := Basis(Vector3.UP, deg_to_rad(yaw))
		lab.position = pos + bs * Vector3(0, h * 0.55, d * 0.5 + 0.012)
		lab.rotation.y = deg_to_rad(yaw)
		b.dyn_root.add_child(lab)
