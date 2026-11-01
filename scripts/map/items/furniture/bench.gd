@tool
extends ItemType
## Upholstered bench, with or without a back.


func _init() -> void:
	id = "bench"
	name = "长凳"
	cat = "家具"
	tuck = "seat"
	params = {length = 1.6, back = true}
	ui = [["length", "长", 0.6, 8.0, 0.05], ["back", "靠背"]]
	box = ["length", 0.9, 0.5]
	handles = [["length", "x"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	Props.bench(b, pos, yaw, p.length, p.back)
