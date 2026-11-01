@tool
extends ItemType
## Extractor hood over a range; origin at its lower front edge height.


func _init() -> void:
	id = "hood"
	name = "油烟罩"
	cat = "家具"
	mount = "wall"
	params = {w = 1.6}
	ui = [["w", "宽", 0.6, 3.0, 0.05]]
	box = ["w", 0.45, 0.7]
	handles = [["w", "x"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	Props.hood(b, pos, yaw, p.w)
