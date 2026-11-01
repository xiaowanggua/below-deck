@tool
extends RoomType
## Ship's office: desks with screens and chairs, filing lockers, a notice board.


func _init() -> void:
	id = "office"
	name = "办公室"
	color = Color(0.44, 0.5, 0.56)
	floor = &"floor_paint_dry"
	wall = &"wall_paint_clean"


func furnish(rb: RoomBox, f: Furnisher) -> void:
	var order := rb.walls_by_length()
	for d: Dictionary in rb.fill(order[0], 1.4, 0.7, 0.4, 2):
		f.emit("desk", d.pos, d.yaw, {w = 1.4, d = 0.7, lamp = false})
		f.emit("monitor", (d.pos as Vector3) + Vector3(0, 0.757, 0) - (d.n as Vector3) * 0.15, d.yaw)
		f.emit("office_chair", (d.pos as Vector3) + (d.n as Vector3) * 0.65, d.yaw + 180.0 + f.rf(-25, 25))
	for c: Dictionary in rb.fill(order[1], 0.5, 0.6, 0.0, 3):
		f.emit("locker", c.pos, c.yaw, {open = false, w = 0.5, h = 1.3, d = 0.6, mat = "paint_grey"})
	var s := rb.slot(order[2], 1.0, 0.3)
	if not s.is_empty():
		f.emit("notices", (s.pos as Vector3) - (s.n as Vector3) * 0.14 + Vector3(0, 1.5, 0), s.yaw, {count = 6, w = 1.0})
	f.light(rb, "on", 1.8)
