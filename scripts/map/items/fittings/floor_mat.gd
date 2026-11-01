@tool
extends ItemType
## Rubber floor mat (soft footsteps).


func _init() -> void:
	id = "floor_mat"
	name = "橡胶地垫"
	cat = "设施"
	params = {w = 3.0, d = 2.0, color = [0.22, 0.22, 0.22]}
	ui = [["w", "宽", 0.5, 8.0, 0.1], ["d", "深", 0.5, 8.0, 0.1], ["color", "颜色", "color"]]
	box = ["w", 0.02, "d"]
	handles = [["w", "x"], ["d", "z"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	k.surface = Kit.SURF_SOFT
	k.push_tint(col(p.color))
	k.box(&"rubber", Vector3(0, 0.01, 0), Vector3(p.w, 0.02, p.d), Basis.IDENTITY, true)
	k.pop_tint()
	k.surface = Kit.SURF_METAL
	k.pop()
