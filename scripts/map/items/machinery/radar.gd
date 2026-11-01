@tool
extends ItemType
## Radar display cabinet.


func _init() -> void:
	id = "radar"
	name = "雷达柜"
	cat = "机械"
	box = [0.9, 1.25, 0.8]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	k.box(&"paint_grey", Vector3(0, 0.6, 0), Vector3(0.9, 1.2, 0.8), Basis.IDENTITY, true)
	k.box(&"screen", Vector3(0, 1.21, 0), Vector3(0.6, 0.01, 0.5), Basis(Vector3.RIGHT, -0.4), false)
	k.pop()
