@tool
extends ItemType
## Tall two-door wardrobe; when open the doors swing out and clothes hang on the rail.


func _init() -> void:
	id = "wardrobe"
	name = "衣柜"
	cat = "家具"
	mount = "wall"
	params = {w = 0.9, h = 2.0, d = 0.55, open = false}
	ui = [["w", "宽", 0.5, 1.6, 0.05], ["h", "高", 1.0, 2.4, 0.05], ["d", "深", 0.3, 0.8, 0.05], ["open", "柜门打开"]]
	box = ["w", "h", "d"]
	handles = [["w", "x"], ["h", "y"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	var w: float = p.w
	var h: float = p.h
	var d: float = p.d
	var fy := 0.07
	var body_h := h - fy
	var front := d * 0.5
	# feet
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.box(&"paint_black", Vector3(sx * (w * 0.5 - 0.07), fy * 0.5, sz * (d * 0.5 - 0.07)),
				Vector3(0.06, fy, 0.06), Basis.IDENTITY, false)
	# top trim
	k.box(&"wood", Vector3(0, h - 0.015, 0), Vector3(w + 0.02, 0.03, d + 0.02), Basis.IDENTITY, false)
	if p.open:
		# open carcass: back, sides, floor and ceiling of the cupboard
		k.box(&"wood", Vector3(0, fy + body_h * 0.5, -front + 0.012), Vector3(w, body_h, 0.024), Basis.IDENTITY, true)
		for sx: float in [-1.0, 1.0]:
			k.box(&"wood", Vector3(sx * (w * 0.5 - 0.012), fy + body_h * 0.5, 0),
				Vector3(0.024, body_h, d - 0.01), Basis.IDENTITY, true)
		k.box(&"wood", Vector3(0, fy + 0.012, 0), Vector3(w, 0.024, d - 0.01), Basis.IDENTITY, false)
		k.box(&"wood", Vector3(0, h - 0.035, 0), Vector3(w, 0.024, d - 0.01), Basis.IDENTITY, false)
		k.box(&"paint_black", Vector3(0, fy + body_h * 0.5, -front + 0.026), Vector3(w - 0.06, body_h - 0.06, 0.004), Basis.IDENTITY, false)
		# rail and a few things on hangers
		k.cyl(&"chrome", Vector3(-w * 0.5 + 0.05, h - 0.32, 0), Vector3(w * 0.5 - 0.05, h - 0.32, 0), 0.012, 8)
		var cloth := [Color(0.18, 0.2, 0.27), Color(0.32, 0.28, 0.22), Color(0.45, 0.45, 0.42), Color(0.2, 0.25, 0.22), Color(0.4, 0.3, 0.3)]
		for i in 5:
			var cx := -w * 0.5 + 0.14 + i * (w - 0.28) / 4.0
			var ch := b.rf(0.45, 0.72)
			k.cyl(&"chrome", Vector3(cx, h - 0.32, 0), Vector3(cx, h - 0.38, 0), 0.006, 6)
			k.push(Transform3D(Basis(Vector3.UP, b.rf(-0.25, 0.25)), Vector3(cx, h - 0.38 - ch * 0.5, 0)))
			k.push_tint(cloth[i])
			k.box(&"fabric", Vector3.ZERO, Vector3(0.13, ch, 0.06), Basis.IDENTITY, false)
			k.pop_tint()
			k.pop()
		# doors swung out
		var door_w := w * 0.5 - 0.012
		var door_h := body_h - 0.06
		for sx: float in [-1.0, 1.0]:
			k.push(Transform3D(Basis(Vector3.UP, deg_to_rad(105.0 if sx > 0.0 else -105.0)),
				Vector3(sx * w * 0.5, 0, front)))
			k.box(&"wood", Vector3(-sx * door_w * 0.5, fy + body_h * 0.5, 0.012),
				Vector3(door_w, door_h, 0.024), Basis.IDENTITY, false)
			k.pop()
	else:
		# closed carcass and two door leaves with a dark centre reveal
		k.box(&"wood", Vector3(0, fy + body_h * 0.5, 0), Vector3(w, body_h, d), Basis.IDENTITY, true)
		k.box(&"paint_black", Vector3(0, fy + body_h * 0.5, front + 0.001), Vector3(0.018, body_h - 0.08, 0.004), Basis.IDENTITY, false)
		var door_w := w * 0.5 - 0.025
		var door_h := body_h - 0.07
		for sx: float in [-1.0, 1.0]:
			var cx := sx * (w * 0.25 - 0.005)
			k.push_tint(Color(1, 1, 1).darkened(b.rf(0.0, 0.12)))
			k.box(&"wood", Vector3(cx, fy + body_h * 0.5, front + 0.012), Vector3(door_w, door_h, 0.024), Basis.IDENTITY, false)
			k.pop_tint()
			# round handle
			k.cyl(&"chrome", Vector3(sx * 0.045, h * 0.55, front + 0.03), Vector3(sx * 0.045, h * 0.55, front + 0.062), 0.016, 10)
			# vent slits near the top
			for i in 3:
				k.box(&"paint_black", Vector3(cx, h - 0.18 - i * 0.04, front + 0.025),
					Vector3(door_w * 0.55, 0.012, 0.004), Basis.IDENTITY, false)
	k.pop()
