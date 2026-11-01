@tool
extends ItemType
## Projected decal: on the floor, or on a wall facing local +Z.


func _init() -> void:
	id = "decal"
	name = "贴花"
	cat = "贴花"
	params = {tex = "decal_grime", size = [1.4, 0.3, 1.4], color = [1.0, 1.0, 1.0, 1.0], wall = false, spin = 0.0, orm = ""}
	handles = [["size", "x"], ["size", "z"]]
	ui = [["tex", "图案", ["decal_grime", "decal_blood", "decal_rust_leak", "decal_scratches", "decal_puddle"]], ["wall", "贴在墙上"], ["spin", "旋转", -180.0, 180.0, 5.0], ["color", "颜色", "color"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var s := vec(p.size)
	if p.wall:
		b.decal(p.tex, pos, s, p.spin, Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3.BACK, col(p.color), p.orm)
	else:
		b.decal(p.tex, pos, s, yaw, Vector3.UP, col(p.color), p.orm)


func local_box(p: Dictionary) -> AABB:
	var s := vec(p.size)
	if p.wall:
		return AABB(Vector3(-s.x * 0.5, -s.z * 0.5, -0.05), Vector3(s.x, s.z, 0.1))
	return AABB(Vector3(-s.x * 0.5, 0, -s.z * 0.5), Vector3(s.x, 0.02, s.z))


func set_from_handle(p: Dictionary, axis: String, length: float) -> bool:
	var s := vec(p.size)
	match axis:
		"x": s.x = clampf(snappedf(length, 0.05), 0.1, 10.0)
		"z": s.z = clampf(snappedf(length, 0.05), 0.1, 10.0)
		_: return false
	p.size = [s.x, s.y, s.z]
	return true
