@tool
extends ItemType
## Small pump skid with a valve wheel and a riser.


func _init() -> void:
	id = "pump_skid"
	name = "泵组"
	cat = "机械"
	box = [0.9, 2.4, 0.6]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	k.box(&"paint_grey", Vector3(0, 0.15, 0), Vector3(0.9, 0.3, 0.6), Basis.IDENTITY, true)
	k.cyl(&"paint_blue", Vector3(-0.3, 0.55, 0), Vector3(0.35, 0.55, 0), 0.22, 16, true, true)
	k.cyl(&"paint_grey", Vector3(0.35, 0.55, 0), Vector3(0.35, 2.4, 0), 0.07, 10)
	k.pop()
	var bs := Basis(Vector3.UP, deg_to_rad(yaw))
	Props.valve_wheel(b, pos + bs * Vector3(0.35, 1.25, 0.1), bs * Vector3.BACK, 0.12, &"paint_red")
