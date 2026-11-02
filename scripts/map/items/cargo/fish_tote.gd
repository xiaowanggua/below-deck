@tool
extends ItemType
## Stackable plastic fish tote, full of iced fish or empty.


func _init() -> void:
	id = "fish_tote"
	name = "鱼箱"
	cat = "货物"
	params = {col = [0.2, 0.35, 0.45], full = true}
	ui = [["col", "颜色", "color"], ["full", "装满"]]
	box = [0.7, 0.3, 0.45]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	Props.fish_tote(b, pos, yaw, ItemType.col(p.col), 3 if p.full else 0)
