@tool
extends ItemType
## Swivel office chair (model).


func _init() -> void:
	id = "office_chair"
	name = "办公椅"
	cat = "家具"
	tuck = "seat"
	box = [0.6, 1.0, 0.6]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	b.model(Props.M % "office_chair", pos, yaw, 1.0, 1, true)
