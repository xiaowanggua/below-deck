@tool
extends RoomType
## Lounge: two sofas, coffee table, a TV glowing with static and a book shelf.


func _init() -> void:
	id = "lounge"
	name = "休息室"
	color = Color(0.5, 0.42, 0.36)
	floor = &"floor_paint_dry"
	wall = &"wall_paint_clean"
	door = "open"


func furnish(rb: RoomBox, f: Furnisher) -> void:
	var order := rb.walls_by_length()
	var s := rb.slot(order[0], 2.0, 0.85)
	if not s.is_empty():
		f.emit("sofa", s.pos, s.yaw, {length = 2.0, color = [0.3, 0.27, 0.24]})
		f.emit("table", (s.pos as Vector3) + (s.n as Vector3) * 1.0, s.yaw, {w = 1.1, d = 0.6, h = 0.45})
		var tv := rb.slot(order[1], 0.6, 0.4)
		if not tv.is_empty():
			f.emit("crt_tv", (tv.pos as Vector3) + Vector3(0, 1.6, 0), tv.yaw, {light = true})
	var s2 := rb.slot(order[2], 1.6, 0.85)
	if not s2.is_empty():
		f.emit("sofa", s2.pos, s2.yaw, {length = 1.6, color = [0.25, 0.27, 0.28]})
	var s3 := rb.slot(order[3], 1.2, 0.35)
	if not s3.is_empty():
		f.emit("shelf", s3.pos, s3.yaw, {w = 1.2, h = 1.8, d = 0.32, levels = 5, fill = "books", mat = "wood"})
	f.emit("rug", rb.center(), 0.0, {w = 2.0, d = 1.5, color = [0.28, 0.2, 0.14]})
	f.cage(rb.center() + Vector3(0, rb.top - rb.y - 0.02, 0), Vector3.DOWN, 1.2, 6.0, true, "dying")
