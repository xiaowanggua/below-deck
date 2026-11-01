@tool
extends ItemType
## Angle-poise desk lamp, optionally lit.


func _init() -> void:
	id = "desk_lamp"
	name = "台灯"
	cat = "家具"
	mount = "surface"
	params = {on = true}
	ui = [["on", "亮着"]]
	box = [0.2, 0.42, 0.3]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	Props.desk_lamp(b, pos, yaw, p.on)
