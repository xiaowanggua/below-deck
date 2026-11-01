@tool
extends ItemType
## Radio set with a screen on top.


func _init() -> void:
	id = "radio_set"
	name = "无线电台"
	cat = "家具"
	mount = "surface"
	box = [0.6, 0.9, 0.35]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	k.box(&"paint_grey", Vector3(0, 0.22, 0), Vector3(0.6, 0.44, 0.35), Basis.IDENTITY, false)
	k.pop()
	Props.monitor(b, pos + Vector3(0, 0.44, 0), yaw)
