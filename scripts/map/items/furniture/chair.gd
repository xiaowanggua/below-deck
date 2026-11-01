@tool
extends ItemType
## Steel-framed chair, upright or knocked over.


func _init() -> void:
	id = "chair"
	name = "椅子"
	cat = "家具"
	tuck = "seat"
	params = {tipped = false}
	ui = [["tipped", "倒地"]]
	box = [0.46, 0.92, 0.48]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	Props.chair(b, pos, yaw, p.tipped)
