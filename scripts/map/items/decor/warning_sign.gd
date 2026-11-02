@tool
extends ItemType
## Free-standing A-frame warning sign, yellow with black hazard stripes.


func _init() -> void:
	id = "warning_sign"
	name = "警示牌"
	cat = "装饰"
	mount = "floor"
	params = {w = 0.5, h = 0.95, stripes = true}
	ui = [["w", "宽", 0.3, 0.9, 0.05], ["h", "高", 0.5, 1.4, 0.05], ["stripes", "斜纹"]]
	box = ["w", "h", 0.55]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	var w: float = p.w
	var h: float = p.h
	var lean := 0.22
	for side: float in [-1.0, 1.0]:
		k.push(Transform3D(Basis(Vector3.RIGHT, side * lean * 0.5), Vector3(0, h * 0.5, side * 0.16)))
		k.box(&"paint_yellow", Vector3(0, 0, 0), Vector3(w, h, 0.02), Basis.IDENTITY, true)
		if p.stripes:
			for i in 4:
				k.box(&"paint_black", Vector3(-w * 0.3 + i * w * 0.2, 0, side * 0.012),
					Vector3(w * 0.09, h * 0.82, 0.004), Basis(Vector3.BACK, 0.5), false)
		else:
			k.box(&"paint_black", Vector3(0, h * 0.12, side * 0.012), Vector3(w * 0.5, h * 0.06, 0.004), Basis.IDENTITY, false)
		k.pop()
	# feet and cross brace
	for sx: float in [-1.0, 1.0]:
		k.box(&"galv", Vector3(sx * w * 0.42, 0.02, 0), Vector3(0.05, 0.04, 0.5), Basis.IDENTITY, false)
	k.box(&"galv", Vector3(0, 0.28, 0), Vector3(w * 0.8, 0.02, 0.02), Basis.IDENTITY, false)
	k.pop()
