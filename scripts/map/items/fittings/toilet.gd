@tool
extends ItemType
## Ship toilet.


func _init() -> void:
	id = "toilet"
	name = "马桶"
	cat = "设施"
	mount = "wall"
	box = [0.4, 0.85, 0.6]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	Props.toilet(b, pos, yaw)
