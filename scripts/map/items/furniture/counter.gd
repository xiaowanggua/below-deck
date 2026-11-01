@tool
extends ItemType
## Galley counter run, front towards +Z.


func _init() -> void:
	id = "counter"
	name = "柜台"
	cat = "家具"
	mount = "wall"
	params = {length = 2.0, d = 0.62, h = 0.9}
	ui = [["length", "长", 0.6, 8.0, 0.05], ["d", "深", 0.4, 1.0, 0.02], ["h", "高", 0.6, 1.2, 0.02]]
	box = ["length", "h", "d"]
	handles = [["length", "x"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	Props.counter(b, pos, yaw, p.length, p.d, p.h)
