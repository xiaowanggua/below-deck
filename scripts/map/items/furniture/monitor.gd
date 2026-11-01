@tool
extends ItemType
## Flat screen on a stand.


func _init() -> void:
	id = "monitor"
	name = "显示器"
	cat = "家具"
	mount = "surface"
	box = [0.52, 0.52, 0.15]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	Props.monitor(b, pos, yaw)
