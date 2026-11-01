@tool
extends ItemType
## Diesel generator set on its bed.


func _init() -> void:
	id = "generator_set"
	name = "发电机组"
	cat = "机械"
	box = [4.4, 2.2, 1.8]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	k.box(&"paint_grey", Vector3(0, 0.2, 0), Vector3(4.4, 0.4, 1.6), Basis.IDENTITY, true)
	k.pop()
	b.model(Props.M % "engine", pos + Vector3(0, 0.4, 0), yaw + 90.0, 3.8)
