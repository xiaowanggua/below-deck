@tool
extends ItemType
## Notice board with papers pinned on it; origin at its centre.


func _init() -> void:
	id = "notices"
	name = "告示板"
	cat = "设施"
	mount = "wall"
	params = {count = 4, w = 0.9}
	ui = [["count", "纸张", 0, 10, 1], ["w", "宽", 0.3, 2.0, 0.05]]
	box = ["w", 0.6, 0.04]
	center = true
	handles = [["w", "x"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	Props.notices(b, pos, yaw, int(p.count), p.w)
