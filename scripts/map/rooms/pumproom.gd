@tool
extends RoomType
## Pump room: three pumps along the wall away from the door, risers into a header.

var kind := "pumproom"


func _init() -> void:
	id = "pumproom"
	name = "泵舱"
	color = Color(0.36, 0.38, 0.52)
	floor = &"diamond"


func furnish(rb: RoomBox, f: Furnisher) -> void:
	var c := rb.center()
	var a := rb.a
	var h := rb.top - rb.y
	var along_x := a.size.x >= a.size.z
	match kind:
		"steering":
			f.emit("steering_gear", c, 0.0, {h = h})
		"purifier":
			for i in 3:
				f.emit("purifier_unit", Vector3(a.position.x + 1.0 + i * 1.5, rb.y, a.position.z + 1.2), 0.0, {h = h})
			f.pipe_run(PackedVector3Array([Vector3(a.position.x + 0.3, rb.top - 0.35, a.position.z + 2.2), Vector3(a.end.x - 0.3, rb.top - 0.35, a.position.z + 2.2)]), 0.06, &"paint_green", rb.top)
		_:
			var wall_z := a.end.z - 0.62 if along_x else 0.0
			var wall_x := a.end.x - 0.62 if not along_x else 0.0
			for d: Dictionary in rb.doors:
				if along_x and absf((d.pos as Vector3).z - a.end.z) < 0.5:
					wall_z = a.position.z + 0.62
				elif not along_x and absf((d.pos as Vector3).x - a.end.x) < 0.5:
					wall_x = a.position.x + 0.62
			var len := a.size.x if along_x else a.size.z
			var start := (a.position.x if along_x else a.position.z)
			var ax := Vector3.RIGHT if along_x else Vector3.BACK
			var n_in := (Vector3.FORWARD if wall_z > c.z else Vector3.BACK) if along_x else (Vector3.LEFT if wall_x > c.x else Vector3.RIGHT)
			var hy := h - 0.4
			var yaw := rad_to_deg(atan2(n_in.x, n_in.z))
			var flip := (Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3.RIGHT).dot(ax) < 0.0
			var risers: Array[Vector3] = []
			for i in 3:
				var t := start + len * (i + 1) / 4.0
				var p2 := Vector3(t, rb.y, wall_z) if along_x else Vector3(wall_x, rb.y, t)
				f.emit("pump_unit", p2, yaw, {hy = hy, flip = flip})
				risers.append(p2 + ax * 0.38 + Vector3(0, hy, 0))
			var e0: Vector3 = risers[0]
			var e1: Vector3 = risers[risers.size() - 1]
			var dir := (e1 - e0).normalized()
			f.pipe_run(PackedVector3Array([e0 - dir * (len * 0.25 + 0.3), e1 + dir * 0.6]), 0.09, &"paint_grey", rb.top, 1.4)
	f.puddle(c + Vector3(0.5, 0, 0.4), 1.2)
	for i in 2:
		var t2 := (i + 1) / 3.0
		var lp := Vector3(lerpf(a.position.x, a.end.x, t2 if along_x else 0.5), rb.top - 0.02, lerpf(a.position.z, a.end.z, 0.5 if along_x else t2))
		f.fluoro(lp, not along_x, "on" if i == 0 else ("flicker" if kind == "pumproom" else "on"), i == 0, 2.2)
	f.omni(c + Vector3(0, h * 0.55, 0), 0.45, maxf(a.size.x, a.size.z) * 0.8)
