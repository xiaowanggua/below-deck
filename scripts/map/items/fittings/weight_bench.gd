@tool
extends ItemType
## Weight bench with a loaded bar on its rack.


func _init() -> void:
	id = "weight_bench"
	name = "举重凳"
	cat = "设施"
	box = [1.9, 1.4, 1.4]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	k.box(&"leather", Vector3(0, 0.45, 0), Vector3(0.3, 0.08, 1.2), Basis.IDENTITY, true)
	k.box(&"paint_black", Vector3(0, 0.2, 0), Vector3(0.08, 0.4, 1.0), Basis.IDENTITY, false)
	for s: float in [-1.0, 1.0]:
		k.box(&"paint_black", Vector3(s * 0.55, 0.6, -0.6), Vector3(0.06, 1.2, 0.06), Basis.IDENTITY, true)
	k.cyl(&"chrome", Vector3(-0.9, 1.15, -0.6), Vector3(0.9, 1.15, -0.6), 0.015, 8)
	for s: float in [-1.0, 1.0]:
		k.cyl(&"paint_black", Vector3(s * 0.75, 1.15, -0.6), Vector3(s * 0.82, 1.15, -0.6), 0.2, 16)
	k.pop()
