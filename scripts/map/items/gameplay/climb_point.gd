@tool
extends ItemType
## Parasite-only climbing route up the face of a container or machine: a hanging strap, a vertical
## pipe or welded rungs. Place it at the foot of the face with +Z (front) pointing away from it and
## set the height to the top surface; the parasite presses E at the foot or on top and is carried
## along a fixed path (scripts/fx/climb_point.gd). The crew can't follow.


func _init() -> void:
	id = "climb_point"
	name = "攀爬点（本体）"
	cat = "玩法"
	params = {style = "strap", h = 2.6}
	ui = [["style", "样式", ["strap", "pipe", "rungs"]], ["h", "顶面高度", 0.8, 6.0, 0.05]]
	box = [0.5, "h", 0.3]
	handles = [["h", "y"]]


## Sits in front of the face it climbs (the face is at z = 0), so it never counts as an overlap.
func local_box(p: Dictionary) -> AABB:
	return AABB(Vector3(-0.25, 0.0, 0.02), Vector3(0.5, float(p.get("h", 2.6)), 0.3))


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var h := float(p.h)
	var k := b.k
	k.push_at(pos, yaw)
	match String(p.style):
		"pipe":
			k.cyl(&"pipe_paint", Vector3(0, 0.05, 0.08), Vector3(0, h + 0.02, 0.08), 0.045, 10)
			k.cyl(&"pipe_paint", Vector3(0, h + 0.02, 0.08), Vector3(0, h + 0.06, -0.25), 0.045, 10)
			for i in 3:
				var y := 0.35 + i * (h - 0.6) / 2.0
				k.box(&"galv", Vector3(0, y, 0.04), Vector3(0.14, 0.04, 0.09), Basis.IDENTITY, false)
			k.cyl(&"galv", Vector3(0, 0.0, 0.08), Vector3(0, 0.05, 0.08), 0.07, 10)
		"rungs":
			var n := maxi(2, int(h / 0.32))
			for i in n:
				var y := 0.3 + i * (h - 0.4) / maxf(n - 1, 1)
				k.box(&"galv", Vector3(0, y, 0.11), Vector3(0.34, 0.025, 0.025), Basis.IDENTITY, false)
				for sx: float in [-0.16, 0.16]:
					k.box(&"galv", Vector3(sx, y, 0.055), Vector3(0.025, 0.025, 0.11), Basis.IDENTITY, false)
		_:
			# a ratchet strap hooked over the top edge, hanging down to a coil on the deck
			k.push_tint(Color(0.85, 0.55, 0.12))
			var pts := [Vector3(0, h + 0.02, -0.12), Vector3(0, h + 0.03, 0.03), Vector3(0.02, h * 0.66, 0.06), Vector3(-0.02, h * 0.33, 0.07), Vector3(0.03, 0.12, 0.1)]
			for i in pts.size() - 1:
				var a: Vector3 = pts[i]
				var c: Vector3 = pts[i + 1]
				var mid := (a + c) * 0.5
				var len := a.distance_to(c)
				var yb := (c - a).normalized()
				var zb := Vector3.RIGHT.cross(yb).normalized()
				k.box(&"fabric", mid, Vector3(0.05, len + 0.01, 0.008), Basis(yb.cross(zb).normalized(), yb, zb), false)
			k.pop_tint()
			k.box(&"galv", Vector3(0, h + 0.01, -0.14), Vector3(0.07, 0.03, 0.05), Basis.IDENTITY, false)
			k.box(&"galv", Vector3(0, h * 0.5, 0.075), Vector3(0.08, 0.1, 0.04), Basis.IDENTITY, false)
			k.cyl(&"fabric", Vector3(0.03, 0.0, 0.25), Vector3(0.03, 0.08, 0.25), 0.12, 12)
	k.pop()
	if b.dyn_root == null:
		return
	var n2: Node3D = preload("res://scripts/fx/climb_point.gd").new()
	n2.name = "Climb_%d" % b.dyn_root.get_child_count()
	n2.set(&"path_local", preload("res://scripts/fx/climb_point.gd").face_path(h))
	n2.position = pos
	n2.rotation.y = deg_to_rad(yaw)
	b.dyn_root.add_child(n2)
