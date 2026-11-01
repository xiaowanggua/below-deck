@tool
extends ItemType
## Upright cylindrical tank.


func _init() -> void:
	id = "tank"
	name = "储罐"
	cat = "机械"
	params = {r = 1.0, h = 3.2, mat = "paint_grey"}
	ui = [["r", "半径", 0.2, 3.0, 0.05], ["h", "高", 0.3, 6.0, 0.1], ["mat", "材质", ["paint_grey", "paint_green", "paint_blue", "metal_rusty", "stainless"]]]
	handles = [["h", "y"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	b.k.cyl(StringName(p.mat), pos, pos + Vector3(0, p.h, 0), p.r, 20, true, true)


func local_box(p: Dictionary) -> AABB:
	var r: float = p.r
	return AABB(Vector3(-r, 0, -r), Vector3(r * 2.0, p.h, r * 2.0))
