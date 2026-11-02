@tool
extends ItemType
## Red alarm bell high on the wall; the host rings it with E and it flashes and sounds.


func _init() -> void:
	id = "alarm_bell"
	name = "警铃"
	cat = "交互"
	mount = "wall"
	box = [0.3, 0.3, 0.2]


func build(b: ShipBuilder, pos: Vector3, yaw: float, _p: Dictionary) -> void:
	var k := b.k
	var y := 2.2
	k.push_at(pos, yaw)
	# round wall plate
	k.cyl(&"galv", Vector3(0, y, -0.012), Vector3(0, y, 0.028), 0.15, 20, true)
	# red dome, squashed towards the room
	k.push_tint(Color(0.95, 0.22, 0.16))
	k.sphere(&"paint_red", Vector3(0, y, 0.085), 0.13, 10, 18, Vector3(1.0, 0.95, 0.62))
	k.torus(&"paint_red", Vector3(0, y, 0.035), Vector3.BACK, 0.13, 0.022, 22, 6)
	k.pop_tint()
	# striker arm and hammer on the right
	k.box(&"galv", Vector3(0.16, y, 0.05), Vector3(0.028, 0.28, 0.028), Basis.IDENTITY, false)
	k.box(&"galv", Vector3(0.1, y + 0.14, 0.085), Vector3(0.14, 0.024, 0.024), Basis.IDENTITY, false)
	k.sphere(&"black_rubber", Vector3(0.035, y + 0.13, 0.1), 0.024, 6, 10)
	# conduit down the bulkhead
	k.pipe(&"galv", PackedVector3Array([
		Vector3(0.03, y - 0.12, 0.0), Vector3(0.03, 1.28, 0.0), Vector3(0.03, 1.23, 0.05)]), 0.016, 8, 0.05)
	k.box(&"galv", Vector3(0.03, 1.2, 0.035), Vector3(0.08, 0.06, 0.07), Basis.IDENTITY, false)
	k.pop()
	ItemType.interact(b, pos, yaw, "alarm", Vector3(0.3, 0.3, 0.2), Vector3(0, 2.25, 0.08),
		{led_at = Vector3(0, y - 0.03, 0.17)})
