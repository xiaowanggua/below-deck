@tool
extends ItemType
## Steering stand with its wheel and two bridge chairs.


func _init() -> void:
	id = "helm"
	name = "舵台"
	cat = "机械"
	box = [5.0, 1.5, 1.2]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	k.box(&"paint_grey", Vector3(0, 0.55, 0), Vector3(0.7, 1.1, 0.6), Basis.IDENTITY, true)
	k.torus(&"paint_black", Vector3(0, 1.25, -0.32), Vector3.BACK, 0.22, 0.02, 20, 6)
	for s: float in [-1.0, 1.0]:
		var cp := Vector3(s * 2.2, 0, 0.3)
		k.cyl(&"chrome", cp, cp + Vector3(0, 0.6, 0), 0.05, 8)
		k.box(&"leather", cp + Vector3(0, 0.68, 0), Vector3(0.6, 0.14, 0.6), Basis.IDENTITY, true)
		k.box(&"leather", cp + Vector3(0, 1.05, 0.28), Vector3(0.6, 0.65, 0.12), Basis.IDENTITY, false)
	k.pop()
