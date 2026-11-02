@tool
extends ItemType
## Wall breaker cabinet: rows of levers, a cable gland below and a status light. The host can open
## and close it with E (a click and the light change); the parasite has no hands.


func _init() -> void:
	id = "breaker_box"
	name = "配电箱"
	cat = "交互"
	mount = "wall"
	params = {open = false, powered = true}
	ui = [["open", "门打开"], ["powered", "通电"]]
	box = [0.72, 0.8, 0.24]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	# back panel and body
	k.box(&"paint_grey", Vector3(0, 1.45, -0.055), Vector3(0.72, 0.8, 0.1), Basis.IDENTITY, true)
	k.box(&"paint_black", Vector3(0, 1.45, 0.0), Vector3(0.62, 0.7, 0.02), Basis.IDENTITY, false)
	# breakers: two columns of levers on a dark rail
	for col: float in [-1.0, 1.0]:
		k.box(&"galv", Vector3(col * 0.16, 1.47, 0.012), Vector3(0.02, 0.56, 0.012), Basis.IDENTITY, false)
		for i in 6:
			var y := 1.22 + i * 0.095
			k.box(&"paint_black", Vector3(col * 0.16, y, 0.035), Vector3(0.11, 0.07, 0.05), Basis.IDENTITY, false)
			k.box(&"paint_grey", Vector3(col * 0.16 + b.rf(-0.015, 0.015), y + 0.012, 0.065), Vector3(0.035, 0.03, 0.022), Basis.IDENTITY, false)
	# warning label and cable gland
	k.box(&"paint_yellow", Vector3(0.24, 1.16, 0.012), Vector3(0.12, 0.06, 0.006), Basis.IDENTITY, false)
	k.cyl(&"galv", Vector3(0, 1.02, -0.05), Vector3(0, 1.02, 0.02), 0.035, 12)
	k.cyl(&"black_rubber", Vector3(0, 0.95, 0.01), Vector3(0, 1.03, 0.01), 0.026, 10)
	for sx: float in [-0.32, 0.32]:
		k.box(&"galv", Vector3(sx, 1.45, -0.005), Vector3(0.03, 0.76, 0.03), Basis.IDENTITY, false)
	# the door, hinged on the left
	var hinge := Vector3(-0.33, 1.45, 0.06)
	k.push(Transform3D(Basis(Vector3.UP, deg_to_rad(-78.0 if p.open else 0.0)), hinge))
	k.box(&"paint_grey", Vector3(0.33, 0, 0), Vector3(0.66, 0.76, 0.03), Basis.IDENTITY, true)
	k.box(&"paint_black", Vector3(0.6, 0, 0.022), Vector3(0.03, 0.14, 0.035), Basis.IDENTITY, false)
	k.box(&"paint_black", Vector3(0.33, 0.3, 0.018), Vector3(0.5, 0.02, 0.006), Basis.IDENTITY, false)
	k.box(&"paint_yellow", Vector3(0.33, -0.2, 0.018), Vector3(0.22, 0.06, 0.006), Basis.IDENTITY, false)
	k.pop()
	k.pop()
	ItemType.interact(b, pos, yaw, "switch", Vector3(0.72, 0.8, 0.24), Vector3(0, 1.45, 0.08), {on = p.powered, led_at = Vector3(0.26, 1.6, 0.09)})
