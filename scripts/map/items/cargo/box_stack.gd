@tool
extends ItemType
## Stack of boxes: columns along X, rows along Z, layers up.


func _init() -> void:
	id = "box_stack"
	name = "箱堆"
	cat = "货物"
	params = {cols = 2, rows = 2, layers = 2, mat = "cardboard", bs = [0.5, 0.4, 0.4], messy = 0.3}
	ui = [["cols", "列", 1, 8, 1], ["rows", "排", 1, 8, 1], ["layers", "层", 1, 10, 1], ["mat", "材质", ["cardboard", "cardboard_frost", "wood"]], ["messy", "凌乱", 0.0, 1.0, 0.05]]
	handles = [["cols", "x"], ["rows", "z"], ["layers", "y"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	Props.box_stack(b, pos, yaw, int(p.cols), int(p.rows), int(p.layers), StringName(p.mat), vec(p.bs), p.messy)


func local_box(p: Dictionary) -> AABB:
	var bs := vec(p.bs)
	var s := Vector3(p.cols * (bs.x + 0.01), p.layers * bs.y, p.rows * (bs.z + 0.01))
	return AABB(Vector3(-s.x * 0.5, 0, -s.z * 0.5), s)


func set_from_handle(p: Dictionary, axis: String, length: float) -> bool:
	var bs := vec(p.bs)
	match axis:
		"x": p.cols = clampi(roundi(length / (bs.x + 0.01)), 1, 8)
		"z": p.rows = clampi(roundi(length / (bs.z + 0.01)), 1, 8)
		"y": p.layers = clampi(roundi(length / bs.y), 1, 10)
		_: return false
	return true
