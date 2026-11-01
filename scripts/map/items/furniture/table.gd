@tool
extends ItemType
## Pedestal table with an optional sea rail.


func _init() -> void:
	id = "table"
	name = "桌子"
	cat = "家具"
	tuck = "table"
	params = {w = 1.2, d = 0.8, h = 0.74, top = "wood", fiddle = true}
	ui = [["w", "宽", 0.4, 8.0, 0.05], ["d", "深", 0.4, 2.0, 0.05], ["h", "高", 0.3, 1.2, 0.01], ["top", "台面", ["wood", "stainless"]], ["fiddle", "防滑边"]]
	box = ["w", "h", "d"]
	handles = [["w", "x"], ["d", "z"], ["h", "y"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	Props.table(b, pos, yaw, p.w, p.d, p.h, StringName(p.top), p.fiddle)
