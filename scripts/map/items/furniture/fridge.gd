@tool
extends ItemType
## Stainless upright fridge.


func _init() -> void:
	id = "fridge"
	name = "冰箱"
	cat = "家具"
	mount = "wall"
	params = {w = 0.75, h = 1.9}
	ui = [["w", "宽", 0.5, 1.5, 0.05], ["h", "高", 0.8, 2.2, 0.05]]
	box = ["w", "h", 0.72]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	Props.fridge(b, pos, yaw, p.w, p.h)
