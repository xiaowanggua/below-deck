@tool
extends ItemType
## Cabin desk with drawers and a little clutter.


func _init() -> void:
	id = "desk"
	name = "书桌"
	cat = "家具"
	tuck = "table"
	mount = "wall"
	params = {w = 1.0, d = 0.55, lamp = false}
	ui = [["w", "宽", 0.6, 2.4, 0.05], ["d", "深", 0.4, 1.0, 0.05], ["lamp", "台灯"]]
	box = ["w", 0.8, "d"]
	handles = [["w", "x"], ["d", "z"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	Props.desk(b, pos, yaw, p.w, p.d, p.lamp)
