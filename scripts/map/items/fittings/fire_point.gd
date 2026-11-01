@tool
extends ItemType
## Fire alarm call point and hose cabinet.


func _init() -> void:
	id = "fire_point"
	name = "消防箱"
	cat = "设施"
	mount = "wall"
	box = [0.7, 1.55, 0.3]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	Props.fire_point(b, pos, yaw)
