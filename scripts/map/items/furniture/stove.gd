@tool
extends ItemType
## Galley range with sea rails and a pot.


func _init() -> void:
	id = "stove"
	name = "灶台"
	cat = "家具"
	mount = "wall"
	box = [0.9, 1.1, 0.7]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	Props.stove(b, pos, yaw)
