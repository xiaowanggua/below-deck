@tool
extends ItemType
## Steel-framed wall mirror at eye height; the glass can be cracked.


func _init() -> void:
	id = "mirror"
	name = "镜子"
	cat = "家具"
	mount = "wall"
	params = {w = 0.6, h = 0.9, cracked = false}
	ui = [["w", "宽", 0.3, 1.2, 0.05], ["h", "高", 0.4, 1.6, 0.05], ["cracked", "镜子裂了"]]
	box = ["w", "h", 0.06]
	handles = [["w", "x"], ["h", "y"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	var w: float = p.w
	var h: float = p.h
	var cy := 1.05 + h * 0.5
	# backing plate and glass
	k.box(&"paint_black", Vector3(0, cy, -0.015), Vector3(w, h, 0.02), Basis.IDENTITY, false)
	k.box(&"mirror", Vector3(0, cy, 0.003), Vector3(w - 0.07, h - 0.07, 0.01), Basis.IDENTITY, false)
	# steel frame
	k.box(&"stainless", Vector3(0, cy + h * 0.5 - 0.02, 0.005), Vector3(w, 0.045, 0.05), Basis.IDENTITY, false)
	k.box(&"stainless", Vector3(0, cy - h * 0.5 + 0.02, 0.005), Vector3(w, 0.045, 0.05), Basis.IDENTITY, false)
	for sx: float in [-1.0, 1.0]:
		k.box(&"stainless", Vector3(sx * (w * 0.5 - 0.02), cy, 0.005), Vector3(0.045, h, 0.05), Basis.IDENTITY, false)
		k.box(&"chrome", Vector3(sx * (w * 0.5 - 0.02), cy + h * 0.5 - 0.02, 0.031), Vector3(0.02, 0.02, 0.002), Basis.IDENTITY, false)
	if p.cracked:
		for i in 5:
			var a := b.rf(-1.2, 1.2)
			var ln := b.rf(0.12, minf(w, h) * 0.42)
			var px := b.rf(-(w - 0.16) * 0.5, (w - 0.16) * 0.5)
			var py := b.rf(-(h - 0.16) * 0.5, (h - 0.16) * 0.5)
			k.box(&"paint_black", Vector3(px, cy + py, 0.009), Vector3(0.003, ln, 0.002),
				Basis(Vector3.BACK, a), false)
	k.pop()
