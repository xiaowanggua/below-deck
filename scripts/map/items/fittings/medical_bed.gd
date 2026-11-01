@tool
extends ItemType
## Sick-bay bed, long side along local Z.


func _init() -> void:
	id = "medical_bed"
	name = "病床"
	cat = "设施"
	mount = "wall"
	params = {sheet = true}
	ui = [["sheet", "床单"]]
	box = [0.8, 1.05, 1.95]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	k.box(&"stainless", Vector3(0, 0.75, 0), Vector3(0.8, 0.05, 1.95), Basis.IDENTITY, true)
	k.box(&"stainless", Vector3(0, 0.37, 0), Vector3(0.7, 0.7, 1.8), Basis.IDENTITY, false)
	if p.sheet:
		k.push_tint(Color(0.82, 0.83, 0.8))
		k.box(&"fabric", Vector3(0, 0.86, 0), Vector3(0.55, 0.2, 1.6), Basis.IDENTITY, false)
		k.sphere(&"fabric", Vector3(0, 0.88, -0.75), 0.14, 6, 12, Vector3(1.1, 0.8, 1.2))
		k.pop_tint()
	k.pop()
