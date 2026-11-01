@tool
extends ItemType
## Steering gear: rudder stock to the deckhead and two hydraulic rams.


func _init() -> void:
	id = "steering_gear"
	name = "舵机"
	cat = "机械"
	params = {h = 4.0}
	ui = [["h", "到天花板", 1.5, 8.0, 0.1]]
	box = [3.3, "h", 0.9]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	k.cyl(&"paint_grey", Vector3.ZERO, Vector3(0, p.h, 0), 0.35, 20, true, true)
	for s: float in [-1.0, 1.0]:
		k.box(&"paint_blue", Vector3(s * 1.2, 0.6, 0), Vector3(0.9, 1.2, 0.7), Basis.IDENTITY, true)
		k.cyl(&"chrome", Vector3(s * 0.75, 0.9, 0), Vector3(s * 0.35, 0.9, 0), 0.07, 10)
	k.pop()
