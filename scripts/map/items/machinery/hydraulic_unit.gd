@tool
extends ItemType
## Hydraulic power pack: tank, motor, pump block, hoses and a pressure gauge.


func _init() -> void:
	id = "hydraulic_unit"
	name = "液压泵站"
	cat = "机械"
	mount = "floor"
	params = {tank = [0.16, 0.26, 0.2]}
	ui = [["tank", "油箱颜色", "color"]]
	box = [1.05, 1.15, 0.72]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	k.push_tint(ItemType.col(p.tank))
	k.box(&"paint_blue", Vector3(0, 0.36, 0), Vector3(1.0, 0.58, 0.66), Basis.IDENTITY, true)
	k.pop_tint()
	k.box(&"galv", Vector3(0, 0.67, 0), Vector3(1.04, 0.04, 0.7), Basis.IDENTITY, true)
	# motor and pump on the lid
	k.cyl(&"paint_black", Vector3(-0.22, 0.75, 0), Vector3(-0.22, 1.03, 0), 0.14, 14)
	k.cyl(&"galv", Vector3(-0.22, 1.03, 0), Vector3(-0.22, 1.09, 0), 0.15, 14)
	for i in 5:
		k.torus(&"paint_black", Vector3(-0.22, 0.79 + i * 0.05, 0), Vector3.UP, 0.145, 0.012, 16, 4)
	k.box(&"galv", Vector3(0.26, 0.84, 0), Vector3(0.4, 0.28, 0.36), Basis.IDENTITY, true)
	k.cyl(&"stainless", Vector3(0.12, 1.0, 0.2), Vector3(0.12, 1.18, 0.2), 0.035, 10)
	k.cyl(&"paint_red", Vector3(0.12, 1.18, 0.2), Vector3(0.12, 1.23, 0.2), 0.045, 10)
	# hoses out to the ends
	k.pipe(&"black_rubber", PackedVector3Array([Vector3(0.4, 0.8, 0.2), Vector3(0.6, 0.55, 0.45), Vector3(0.62, 0.18, 0.55)]), 0.022, 8, 0.12)
	k.pipe(&"black_rubber", PackedVector3Array([Vector3(-0.4, 0.72, 0.2), Vector3(-0.55, 0.45, 0.4), Vector3(-0.55, 0.2, 0.5)]), 0.02, 8, 0.12)
	for sx: float in [-0.55, 0.55]:
		k.cyl(&"galv", Vector3(sx, 0.1, 0.3), Vector3(sx, 0.35, 0.3), 0.018, 8)
	# control box, gauge, warning plate
	k.box(&"paint_grey", Vector3(-0.08, 1.0, 0.33), Vector3(0.22, 0.18, 0.06), Basis.IDENTITY, false)
	for i in 4:
		k.box(&"led_green" if i == 0 else &"paint_black", Vector3(-0.15 + i * 0.045, 1.02, 0.365), Vector3(0.02, 0.02, 0.008), Basis.IDENTITY, false)
	k.box(&"paint_yellow", Vector3(0.3, 0.45, 0.34), Vector3(0.18, 0.09, 0.006), Basis.IDENTITY, false)
	k.pop()
	Props.gauge(b, pos + Vector3(0.52, 0.75, 0.3).rotated(Vector3.UP, deg_to_rad(yaw)), Vector3(1, 0, 0).rotated(Vector3.UP, deg_to_rad(yaw)), 0.06)
