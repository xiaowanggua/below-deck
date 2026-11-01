@tool
extends ItemType
## Coat hook with oilskins or a survival suit.


func _init() -> void:
	id = "hanging_gear"
	name = "挂衣"
	cat = "设施"
	mount = "wall"
	params = {kind = "oilskin", size = 1.3}
	ui = [["kind", "衣物", ["oilskin", "survival_suit", "life_jacket"]], ["size", "大小", 0.5, 2.0, 0.05]]
	box = [0.6, 1.3, 0.4]
	hang = 1.3


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	Props.hanging_gear(b, pos, yaw, p.kind, p.size)
