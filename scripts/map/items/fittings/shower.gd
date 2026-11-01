@tool
extends ItemType
## Shower tray and head against a wall.


func _init() -> void:
	id = "shower"
	name = "淋浴"
	cat = "设施"
	mount = "wall"
	box = [1.0, 2.25, 1.0]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	k.box(&"stainless", Vector3(0, 0.04, 0), Vector3(1.0, 0.08, 1.0), Basis.IDENTITY, true)
	k.pipe(&"chrome", PackedVector3Array([Vector3(0, 2.2, -0.5), Vector3(0, 2.2, -0.2), Vector3(0, 2.05, -0.1)]), 0.012, 6, 0.05)
	k.pop()
