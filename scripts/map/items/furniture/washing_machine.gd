@tool
extends ItemType
## Front-loading washing machine.


func _init() -> void:
	id = "washing_machine"
	name = "洗衣机"
	cat = "家具"
	mount = "wall"
	box = [0.6, 0.86, 0.62]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	Props.washing_machine(b, pos, yaw)
