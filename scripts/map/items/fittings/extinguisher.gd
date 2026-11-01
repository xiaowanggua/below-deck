@tool
extends ItemType
## Wall bracket with an extinguisher.


func _init() -> void:
	id = "extinguisher"
	name = "灭火器"
	cat = "设施"
	mount = "wall"
	box = [0.25, 0.95, 0.25]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	Props.extinguisher(b, pos, yaw)
