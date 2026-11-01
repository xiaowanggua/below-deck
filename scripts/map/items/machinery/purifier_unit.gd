@tool
extends ItemType
## Fuel purifier with its outlet riser up to the header (local +Z).


func _init() -> void:
	id = "purifier_unit"
	name = "分油机"
	cat = "机械"
	params = {h = 4.0}
	ui = [["h", "到集管", 2.5, 8.0, 0.1]]
	box = [1.0, "h", 2.0]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	var h: float = p.h
	k.push_at(pos, yaw)
	k.box(&"paint_green", Vector3(0, 0.4, 0), Vector3(1.0, 0.8, 1.0), Basis.IDENTITY, true)
	k.cyl(&"stainless", Vector3(0, 0.8, 0), Vector3(0, 1.6, 0), 0.32, 18, true, true)
	k.cone(&"stainless", Vector3(0, 1.6, 0), Vector3(0, 1.9, 0), 0.32, 0.1, 18)
	k.pipe(&"paint_green", PackedVector3Array([Vector3(0, 1.9, 0), Vector3(0, h - 0.35, 0), Vector3(0, h - 0.35, 1.0)]), 0.05, 10, 0.12)
	k.pop()
	var bs := Basis(Vector3.UP, deg_to_rad(yaw))
	Props.gauge(b, pos + bs * Vector3(0, 1.2, 0.33), bs * Vector3.BACK, 0.06)
