@tool
extends ItemType
## Wooden cable drum on a stand with the cable wound on it and a loose end on the floor.


func _init() -> void:
	id = "cable_coil"
	name = "电缆盘"
	cat = "装饰"
	mount = "floor"
	params = {r = 0.28, full = true}
	ui = [["r", "盘半径", 0.15, 0.5, 0.01], ["full", "有电缆"]]
	box = [0.7, 0.8, 0.6]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	var r: float = p.r
	# stand
	for sx: float in [-1.0, 1.0]:
		k.box(&"galv", Vector3(sx * (r + 0.1), 0.03, 0), Vector3(0.08, 0.06, 0.5), Basis.IDENTITY, true)
		k.box(&"galv", Vector3(sx * (r + 0.1), 0.26, 0), Vector3(0.05, 0.46, 0.05), Basis.IDENTITY, true)
		k.cyl(&"paint_black", Vector3(sx * (r + 0.1), 0.26, 0), Vector3(sx * (r + 0.4), 0.26, 0), 0.025, 10)
	# drum: two cheeks and the core
	for sx2: float in [-1.0, 1.0]:
		k.cyl(&"wood", Vector3(sx2 * 0.12, 0.42, 0), Vector3(sx2 * 0.16, 0.42, 0), r, 20)
	k.cyl(&"wood", Vector3(-0.1, 0.42, 0), Vector3(0.1, 0.42, 0), r * 0.55, 16)
	if p.full:
		k.cyl(&"black_rubber", Vector3(-0.1, 0.42, 0), Vector3(0.1, 0.42, 0), r * 0.9, 20)
		for i in 4:
			k.torus(&"black_rubber", Vector3(-0.08 + i * 0.05, 0.42, 0), Vector3.RIGHT, r * 0.9, 0.018, 20, 4)
		k.pipe(&"black_rubber", PackedVector3Array([Vector3(r * 0.8, 0.3, 0.1), Vector3(r * 0.7, 0.04, 0.3), Vector3(r * 0.3, 0.02, 0.5)]), 0.02, 8, 0.15)
	k.box(&"paint_yellow", Vector3(0, 0.46, r * 0.86), Vector3(0.14, 0.08, 0.006), Basis.IDENTITY, false)
	k.pop()
