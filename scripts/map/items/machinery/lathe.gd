@tool
extends ItemType
## Workshop lathe along the wall (local X).


func _init() -> void:
	id = "lathe"
	name = "车床"
	cat = "机械"
	mount = "wall"
	box = [1.6, 1.2, 0.7]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	k.box(&"paint_green", Vector3(0, 0.45, 0), Vector3(1.6, 0.9, 0.6), Basis.IDENTITY, true)
	k.box(&"paint_green", Vector3(-0.55, 1.05, 0), Vector3(0.5, 0.35, 0.5), Basis.IDENTITY, true)
	k.cyl(&"stainless", Vector3(-0.3, 1.0, 0), Vector3(0.5, 1.0, 0), 0.05, 10)
	k.pop()
