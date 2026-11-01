@tool
extends ItemType
## Bench vice.


func _init() -> void:
	id = "vice"
	name = "台钳"
	cat = "设施"
	mount = "surface"
	box = [0.18, 0.14, 0.12]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	k.box(&"paint_blue", Vector3(0, 0.07, 0), Vector3(0.18, 0.14, 0.12), Basis.IDENTITY, false)
	k.pop()
