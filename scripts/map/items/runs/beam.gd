@tool
extends ItemType
## Steel beam / frame member: a painted box standing on its origin.


func _init() -> void:
	id = "beam"
	name = "梁"
	cat = "管线"
	mount = "free"
	params = {w = 0.18, h = 0.7, d = 24.0, mat = "frame_paint"}
	ui = [["w", "宽", 0.02, 30.0, 0.02], ["h", "高", 0.02, 10.0, 0.02], ["d", "长", 0.02, 60.0, 0.05], ["mat", "材质", ["frame_paint", "paint_grey", "paint_black", "metal_rusty", "galv"]]]
	box = ["w", "h", "d"]
	handles = [["w", "x"], ["h", "y"], ["d", "z"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	k.box(StringName(p.mat), Vector3(0, p.h * 0.5, 0), Vector3(p.w, p.h, p.d), Basis.IDENTITY, false)
	k.pop()
