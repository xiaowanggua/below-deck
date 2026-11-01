@tool
extends ItemType
## Steel drum, standing or lying.


func _init() -> void:
	id = "barrel"
	name = "油桶"
	cat = "货物"
	params = {color = [0.2, 0.24, 0.27], lying = false}
	ui = [["color", "颜色", "color"], ["lying", "躺倒"]]
	box = [0.6, 0.9, 0.6]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	Props.barrel(b, pos, col(p.color), p.lying)
