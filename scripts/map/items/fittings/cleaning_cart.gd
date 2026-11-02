@tool
extends ItemType
## Yellow housekeeping cart: two shelves, push handle, castors, bottles and cloths.


func _init() -> void:
	id = "cleaning_cart"
	name = "清洁推车"
	cat = "设施"
	params = {bags = true}
	ui = [["bags", "挂垃圾袋"]]
	box = [0.7, 1.0, 0.5]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	# frame
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.box(&"paint_yellow", Vector3(sx * 0.32, 0.51, sz * 0.22), Vector3(0.028, 0.9, 0.028), Basis.IDENTITY, true)
	for y: float in [0.3, 0.78]:
		k.box(&"paint_yellow", Vector3(0, y, 0), Vector3(0.68, 0.026, 0.46), Basis.IDENTITY, false)
	# push handle
	for sx: float in [-1.0, 1.0]:
		k.cyl(&"paint_yellow", Vector3(sx * 0.3, 0.94, -0.22), Vector3(sx * 0.3, 1.0, -0.22), 0.015, 8)
	k.cyl(&"paint_yellow", Vector3(-0.3, 1.0, -0.22), Vector3(0.3, 1.0, -0.22), 0.015, 8)
	# castors
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var c := Vector3(sx * 0.3, 0.045, sz * 0.2)
			k.cyl(&"paint_black", c - Vector3(0, 0.04, 0), c, 0.012, 6)
			k.cyl(&"black_rubber", c - Vector3(0.022, 0, 0), c + Vector3(0.022, 0, 0), 0.04, 10)
	# bottles and cleaning liquids on the top shelf
	var cols := [Color(0.2, 0.4, 0.75), Color(0.25, 0.55, 0.3), Color(0.85, 0.84, 0.78), Color(0.8, 0.65, 0.15), Color(0.6, 0.25, 0.3)]
	for i in 5:
		var bx := -0.22 + i * 0.11
		var bz := b.rf(-0.09, 0.09)
		var bh := b.rf(0.11, 0.16)
		k.push_tint(cols[i])
		k.cyl(&"plastic", Vector3(bx, 0.795, bz), Vector3(bx, 0.795 + bh, bz), 0.027, 8)
		k.cyl(&"plastic", Vector3(bx, 0.795 + bh, bz), Vector3(bx, 0.795 + bh + 0.025, bz), 0.014, 6)
		k.pop_tint()
	# folded cloths on the lower shelf
	for i in 3:
		k.push_tint(Color(0.55, 0.6, 0.62).darkened(b.rf(0.0, 0.25)))
		k.box(&"fabric", Vector3(-0.16 + i * 0.13, 0.322 + i * 0.05, 0.03), Vector3(0.16, 0.045, 0.2),
			Basis(Vector3.UP, b.rf(-0.15, 0.15)), false)
		k.pop_tint()
	if p.bags:
		# dark bag hooked to the side of the top shelf
		k.push_tint(Color(0.11, 0.12, 0.13))
		k.sphere(&"plastic", Vector3(0.22, 0.59, 0.17), 0.11, 6, 10, Vector3(0.85, 1.25, 0.8))
		k.torus(&"plastic", Vector3(0.22, 0.7, 0.17), Vector3.UP, 0.055, 0.012, 12, 6)
		k.pop_tint()
	k.pop()
