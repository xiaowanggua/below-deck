@tool
extends ItemType
## Wooden pallet.


func _init() -> void:
	id = "pallet"
	name = "托盘"
	cat = "货物"
	box = [1.2, 0.15, 1.2]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	Props.pallet(b, pos, yaw)
