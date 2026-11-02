@tool
extends ItemType
## Wall ventilation fan: square housing, four blades behind a wire guard, duct collar behind.


func _init() -> void:
	id = "ventilation_fan"
	name = "通风机"
	cat = "机械"
	mount = "wall"
	params = {running = true, size = 0.9}
	ui = [["running", "运转"], ["size", "边长", 0.5, 1.4, 0.05]]
	box = ["size", "size", 0.5]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	var s: float = p.size
	var c := Vector3(0, 1.7, 0.14)
	# housing frame and duct behind
	k.aabb(&"paint_grey", c - Vector3(s * 0.5, s * 0.5, 0.22), c + Vector3(s * 0.5, s * 0.5, 0.06), true)
	k.aabb(&"paint_black", c - Vector3(s * 0.42, s * 0.42, 0.21), c + Vector3(s * 0.42, s * 0.42, 0.07), false)
	k.cyl(&"galv", Vector3(0, 1.7, -0.05), Vector3(0, 1.7, -0.3), s * 0.36, 18)
	k.cyl(&"paint_black", Vector3(0, 1.7, 0.06), Vector3(0, 1.7, 0.1), s * 0.38, 18)
	# four blades
	for i in 4:
		var a := deg_to_rad(45.0 + i * 90.0)
		var d := Vector3(cos(a), sin(a), 0)
		k.box(&"galv", c + d * s * 0.18, Vector3(s * 0.32, s * 0.16, 0.02),
			Basis(Vector3.BACK, a) * Basis(Vector3.RIGHT, 0.35), false)
	k.cyl(&"paint_black", Vector3(0, 1.7, 0.11), Vector3(0, 1.7, 0.2), s * 0.07, 12)
	# wire guard: rings and radial wires
	for i in 3:
		k.torus(&"galv", Vector3(0, 1.7, 0.22), Vector3.BACK, s * (0.14 + i * 0.11), 0.006, 24, 4)
	for i in 8:
		var a2 := TAU * i / 8.0
		k.cyl(&"galv", Vector3(0, 1.7, 0.22), Vector3(cos(a2) * s * 0.37, 1.7 + sin(a2) * s * 0.37, 0.22), 0.004, 4)
	k.pop()
