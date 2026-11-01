@tool
extends RoomType
## Conference room: one long table, chairs either side, a screen on the wall.


func _init() -> void:
	id = "conference"
	name = "会议室"
	color = Color(0.46, 0.46, 0.56)
	floor = &"floor_paint_dry"
	wall = &"wall_paint_clean"
	door = "open"


func furnish(rb: RoomBox, f: Furnisher) -> void:
	var a := rb.a
	var along_x := a.size.x >= a.size.z
	var len := (a.size.x if along_x else a.size.z) - 2.0
	f.emit("table", rb.center(), 0.0 if along_x else 90.0, {w = len, d = 1.2, h = 0.74, top = "wood", fiddle = false})
	var n := int(len / 0.8)
	for i in n:
		var t := -len * 0.5 + 0.4 + i * 0.8
		for s: float in [-1.0, 1.0]:
			var p := rb.center() + (Vector3(t, 0, s * 0.85) if along_x else Vector3(s * 0.85, 0, t))
			var yaw := (180.0 if s < 0 else 0.0) if along_x else (-90.0 if s < 0 else 90.0)
			if f.chance(0.7):
				f.emit("office_chair", p, yaw + f.rf(-25, 25))
	var order := rb.walls_by_length()
	var sc := rb.slot(order[2], 1.6, 0.1)
	if not sc.is_empty():
		f.emit("wall_panel", (sc.pos as Vector3) + Vector3(0, 1.5, 0), sc.yaw, {w = 1.6, h = 0.9, mat = "screen"})
	f.light(rb, "on", 1.8)
