@tool
extends ItemType
## Galley island with a rack of swinging pots hung from the deckhead.


func _init() -> void:
	id = "galley_island"
	name = "厨房中岛"
	cat = "设施"
	params = {ceil = 2.8}
	ui = [["ceil", "到天花板", 2.2, 4.0, 0.05]]
	box = [1.6, 2.2, 0.8]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	var top: float = p.ceil
	k.push_at(pos, yaw)
	k.box(&"stainless", Vector3(0, 0.45, 0), Vector3(1.6, 0.9, 0.8), Basis.IDENTITY, true)
	k.pipe(&"chrome", PackedVector3Array([Vector3(-0.8, 2.15, 0), Vector3(0.8, 2.15, 0)]), 0.016, 8)
	for i in 3:
		k.cyl(&"chrome", Vector3(-0.6 + i * 0.6, 2.13, 0), Vector3(-0.6 + i * 0.6, top, 0), 0.008, 4)
	k.pop()
	var bs := Basis(Vector3.UP, deg_to_rad(yaw))
	for i in 3:
		b.swinging_lamp(pos + bs * Vector3(-0.6 + i * 0.6, 2.13, 0), b.rf(0.12, 0.3), {style = "pot", shadow = false})
