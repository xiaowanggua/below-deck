@tool
extends ItemType
## Deck winch: two red side plates, a horizontal drum, a crank with a grip and a rope running out;
## the host can work it with E.


func _init() -> void:
	id = "winch"
	name = "绞盘"
	cat = "交互"
	box = [0.9, 0.75, 0.65]


func build(b: ShipBuilder, pos: Vector3, yaw: float, _p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	# bed plate and bolts
	k.box(&"paint_grey", Vector3(0, 0.035, 0), Vector3(0.72, 0.07, 0.5), Basis.IDENTITY, true)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.cyl(&"chrome", Vector3(sx * 0.3, 0.07, sz * 0.2), Vector3(sx * 0.3, 0.085, sz * 0.2), 0.018, 6)
	# side plates
	for sx: float in [-1.0, 1.0]:
		k.box(&"paint_red", Vector3(sx * 0.3, 0.4, 0), Vector3(0.06, 0.66, 0.42), Basis.IDENTITY, true)
		k.cyl(&"galv", Vector3(sx * 0.3, 0.72, 0), Vector3(sx * 0.3, 0.73, 0.28), 0.02, 6)
	# axle and drum
	k.cyl(&"chrome", Vector3(-0.36, 0.42, 0), Vector3(0.36, 0.42, 0), 0.032, 10)
	k.cyl(&"galv", Vector3(-0.26, 0.42, 0), Vector3(0.26, 0.42, 0), 0.13, 16)
	# rope wound on the drum
	k.push_tint(Color(0.5, 0.4, 0.26))
	for i in 8:
		var x := -0.21 + i * 0.06
		k.torus(&"rubber", Vector3(x, 0.42, 0), Vector3.RIGHT, 0.132, 0.011, 18, 5)
	# rope running out over the bow
	k.sweep(&"rubber", PackedVector3Array([
		Vector3(0, 0.555, 0.06), Vector3(0, 0.55, 0.3), Vector3(0.02, 0.22, 0.46),
		Vector3(0.04, 0.03, 0.58)]), 0.022, 7, true, true)
	k.pop_tint()
	# crank on the right: arm, hub and rubber grip
	k.cyl(&"paint_grey", Vector3(0.36, 0.42, 0), Vector3(0.4, 0.42, 0), 0.05, 10)
	k.box(&"paint_red", Vector3(0.4, 0.52, 0), Vector3(0.04, 0.24, 0.04), Basis.IDENTITY, false)
	k.cyl(&"black_rubber", Vector3(0.4, 0.64, 0), Vector3(0.48, 0.64, 0), 0.024, 8)
	k.pop()
	ItemType.interact(b, pos, yaw, "winch", Vector3(0.9, 0.7, 0.6), Vector3(0, 0.55, 0),
		{led_at = Vector3(0.27, 0.55, 0.218)})
