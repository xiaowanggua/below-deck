@tool
extends ItemType
## Woven laundry basket with slatted sides and, optionally, a pile of clothes in it.


func _init() -> void:
	id = "laundry_basket"
	name = "洗衣篮"
	cat = "设施"
	params = {full = true}
	ui = [["full", "装满衣服"]]
	box = [0.5, 0.4, 0.4]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	var w := 0.5
	var d := 0.4
	var h := 0.4
	# frame posts and bottom
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.box(&"wood", Vector3(sx * (w * 0.5 - 0.018), h * 0.5, sz * (d * 0.5 - 0.018)),
				Vector3(0.036, h, 0.036), Basis.IDENTITY, true)
	k.box(&"cardboard", Vector3(0, 0.02, 0), Vector3(w - 0.05, 0.025, d - 0.05), Basis.IDENTITY, false)
	# woven slats with gaps
	var rows := 6
	var step := (h - 0.08) / rows
	for r in rows:
		var sy := 0.04 + step * (r + 0.5)
		k.push_tint(Color(1, 1, 1).darkened(b.rf(0.0, 0.25)))
		for sz: float in [-1.0, 1.0]:
			k.box(&"cardboard", Vector3(0, sy, sz * (d * 0.5 - 0.006)), Vector3(w - 0.07, step * 0.62, 0.014),
				Basis.IDENTITY, false)
		for sx: float in [-1.0, 1.0]:
			k.box(&"cardboard", Vector3(sx * (w * 0.5 - 0.006), sy, 0), Vector3(0.014, step * 0.62, d - 0.07),
				Basis.IDENTITY, false)
		k.pop_tint()
	# top rim
	for sz: float in [-1.0, 1.0]:
		k.box(&"wood", Vector3(0, h - 0.015, sz * (d * 0.5 - 0.015)), Vector3(w, 0.03, 0.03), Basis.IDENTITY, false)
	for sx: float in [-1.0, 1.0]:
		k.box(&"wood", Vector3(sx * (w * 0.5 - 0.015), h - 0.015, 0), Vector3(0.03, 0.03, d), Basis.IDENTITY, false)
	if p.full:
		var cols := [Color(0.8, 0.8, 0.76), Color(0.42, 0.5, 0.6), Color(0.55, 0.3, 0.3), Color(0.65, 0.62, 0.52), Color(0.3, 0.34, 0.4)]
		for i in 6:
			var cx := b.rf(-w * 0.32, w * 0.32)
			var cz := b.rf(-d * 0.28, d * 0.28)
			var cy := h - 0.01 + b.rf(0.0, 0.06)
			k.push_tint(cols[i % cols.size()].darkened(b.rf(0.0, 0.15)))
			k.sphere(&"fabric", Vector3(cx, cy, cz), b.rf(0.09, 0.13), 6, 10,
				Vector3(b.rf(0.9, 1.3), b.rf(0.55, 0.8), b.rf(0.9, 1.2)))
			k.pop_tint()
		# a cloth hanging over the front rim
		k.push_tint(cols[1])
		k.box(&"fabric", Vector3(0.05, 0.33, d * 0.5 + 0.012), Vector3(0.22, 0.24, 0.012),
			Basis(Vector3.RIGHT, 0.1), false)
		k.pop_tint()
	k.pop()
