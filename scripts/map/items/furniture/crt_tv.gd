@tool
extends ItemType
## CRT on a bracket showing static; origin at the centre of the set.


func _init() -> void:
	id = "crt_tv"
	name = "显像管电视"
	cat = "家具"
	mount = "wall"
	params = {light = true}
	ui = [["light", "屏幕发光"]]
	box = [0.52, 0.45, 0.6]
	center = true


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	Props.crt_tv(b, pos, yaw, p.light)
