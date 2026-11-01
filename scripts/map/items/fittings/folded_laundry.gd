@tool
extends ItemType
## A few folded garments on a surface.


func _init() -> void:
	id = "folded_laundry"
	name = "叠好的衣物"
	cat = "设施"
	mount = "surface"
	box = [1.4, 0.15, 0.5]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	k.push_tint(Color(0.5, 0.52, 0.56))
	for i in 4:
		k.box(&"fabric", Vector3(b.rf(-0.6, 0.6), 0.03 + i * 0.03, b.rf(-0.2, 0.2)), Vector3(0.4, 0.03, 0.3), Basis(Vector3.UP, b.rf(-0.5, 0.5)), false)
	k.pop_tint()
	k.pop()
