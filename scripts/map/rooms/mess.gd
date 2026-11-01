@tool
extends RoomType
## Mess room: two long tables with benches, a TV, a servery and a chair knocked over.


func _init() -> void:
	id = "mess"
	name = "餐厅"
	color = Color(0.6, 0.5, 0.4)
	floor = &"tiles_checker"
	wall = &"wall_paint_clean"
	surface = Kit.SURF_TILE
	door = "open"


func furnish(rb: RoomBox, f: Furnisher) -> void:
	var a := rb.a
	var along_x := a.size.x >= a.size.z
	var len := (a.size.x if along_x else a.size.z) - 2.4
	for row in 2:
		var off := (row - 0.5) * minf(a.size.z if along_x else a.size.x, 5.0) * 0.5
		var p := rb.center() + (Vector3(0, 0, off) if along_x else Vector3(off, 0, 0))
		var yaw := 0.0 if along_x else 90.0
		f.emit("table", p, yaw, {w = len, d = 0.8})
		f.emit("bench", p + (Vector3(0, 0, -0.7) if along_x else Vector3(-0.7, 0, 0)), yaw, {length = len, back = false})
		f.emit("bench", p + (Vector3(0, 0, 0.7) if along_x else Vector3(0.7, 0, 0)), yaw + 180.0, {length = len, back = false})
		f.emit("tabletop_clutter", p + Vector3(0, 0.76, 0), yaw, {length = len})
	var order := rb.walls_by_length()
	var tv := rb.slot(order[1], 0.6, 0.4)
	if not tv.is_empty():
		f.emit("crt_tv", (tv.pos as Vector3) + Vector3(0, 1.9, 0), tv.yaw, {light = false})
	var sv := rb.slot(order[2], 2.0, 0.62)
	if not sv.is_empty():
		f.emit("counter", sv.pos, sv.yaw, {length = 2.0})
	f.emit("chair", rb.center() + Vector3(f.rf(-2, 2), 0, f.rf(-1, 1)), f.rf(0, 360), {tipped = true})
	f.decal("decal_blood", rb.center() + Vector3(-1.5, 0.01, 0.3), Vector3(1.4, 0.3, 1.0), 10.0, Vector3.UP, Color(1, 1, 1, 0.7))
	f.light(rb, "on", 2.0)
