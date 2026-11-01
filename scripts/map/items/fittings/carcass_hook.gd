@tool
extends ItemType
## Cold-store hook with a shark swinging from it; origin at the hook.


func _init() -> void:
	id = "carcass_hook"
	name = "吊钩挂鱼"
	cat = "设施"
	mount = "ceiling"
	box = [0.6, 2.2, 1.2]
	hang = 2.2


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	var shark := b.model(Props.M % "shark", Vector3.ZERO, 0.0, 2.0, 1, false)
	k.push_at(pos, yaw)
	k.box(&"steel_frost", Vector3(0, 0.02, 0), Vector3(0.1, 0.12, 1.2), Basis.IDENTITY, false)
	k.pop()
	if shark:
		b.swinging_lamp(pos, 0.25, {style = "hook", shadow = false, payload = shark})
