@tool
extends ItemType
## A tall stack of lashed crates the host can push over (E): it falls away from the pusher, killing
## the crew under it (scripts/fx/topple_stack.gd). Blocks the crew's navmesh where it stands / lies.


func _init() -> void:
	id = "topple_stack"
	name = "可推倒货堆"
	cat = "玩法"
	params = {w = 1.3, h = 2.6, d = 1.3}
	ui = [["w", "宽", 0.8, 2.4, 0.05], ["h", "高", 1.6, 3.6, 0.05], ["d", "深", 0.8, 2.4, 0.05]]
	box = ["w", "h", "d"]
	handles = [["w", "x"], ["h", "y"], ["d", "z"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	if b.dyn_root == null:
		return
	var s := Vector3(float(p.w), float(p.h), float(p.d))
	var n: Node3D = preload("res://scripts/fx/topple_stack.gd").new()
	n.name = "Topple_%d" % b.dyn_root.get_child_count()
	n.set(&"size", s)
	n.set(&"mats", b.mats)
	n.set(&"zone", b.cur_zone)
	n.set(&"seed_v", hash(Vector3i(roundi(pos.x * 10.0), 0, roundi(pos.z * 10.0))))
	n.position = pos
	n.rotation.y = deg_to_rad(yaw)
	b.dyn_root.add_child(n)
	var bs := Basis(Vector3.UP, deg_to_rad(yaw))
	b.nav_extra(n, b.nav_box_faces(pos + Vector3(0, s.y * 0.5, 0), s, bs))
