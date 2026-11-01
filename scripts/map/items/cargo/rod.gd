@tool
extends ItemType
## Bar or pipe lying along local X from the origin.


func _init() -> void:
	id = "rod"
	name = "钢条"
	cat = "货物"
	params = {length = 3.2, r = 0.02, mat = "galv"}
	ui = [["length", "长", 0.2, 10.0, 0.05], ["r", "半径", 0.005, 0.3, 0.005], ["mat", "材质", ["galv", "metal_rusty", "paint_grey", "stainless"]]]
	handles = [["length", "x"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var d := Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3.RIGHT
	b.k.cyl(StringName(p.mat), pos, pos + d * float(p.length), p.r, 6)


func local_box(p: Dictionary) -> AABB:
	var r: float = maxf(p.r, 0.03)
	return AABB(Vector3(0, -r, -r), Vector3(p.length, r * 2.0, r * 2.0))
