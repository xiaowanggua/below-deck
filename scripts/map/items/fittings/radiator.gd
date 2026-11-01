@tool
extends ItemType
## Finned radiator.


func _init() -> void:
	id = "radiator"
	name = "暖气片"
	cat = "设施"
	mount = "wall"
	params = {length = 1.0, glow = false}
	ui = [["length", "长", 0.3, 3.0, 0.06], ["glow", "发热"]]
	box = ["length", 0.75, 0.12]
	handles = [["length", "x"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	Props.radiator(b, pos, yaw, p.length, p.glow)
