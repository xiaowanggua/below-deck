@tool
extends RoomType
## Officer's cabin: single berth, writing desk, sofa and coffee table, wooden lockers and books.

var captain := false


func _init() -> void:
	id = "cabin_officer"
	name = "高级船员舱"
	color = Color(0.4, 0.46, 0.56)
	floor = &"floor_paint_dry"
	wall = &"wall_paint_clean"
	surface = Kit.SURF_WOOD


func furnish(rb: RoomBox, f: Furnisher) -> void:
	var order := rb.walls_by_length()
	var s := rb.slot(order[0], 2.1, 1.0)
	if not s.is_empty():
		f.emit("bunk", s.pos, s.yaw, {tiers = 1})
	var s2 := rb.slot(order[0], 1.4, 0.6)
	if not s2.is_empty():
		f.emit("desk", s2.pos, s2.yaw, {w = 1.4, d = 0.6, lamp = false})
		f.emit("desk_lamp", s2.pos + Vector3(0, 0.757, 0) + (s2.dir as Vector3) * 0.45, s2.yaw)
		f.emit("office_chair", s2.pos + (s2.n as Vector3) * 0.6, s2.yaw + 180.0 + f.rf(-30, 30))
	var s3 := rb.slot(order[1], 1.9, 0.85)
	if not s3.is_empty():
		var c := Color(0.25, 0.22, 0.2) if captain else Color(0.3, 0.32, 0.3)
		f.emit("sofa", s3.pos, s3.yaw, {length = 1.9, color = [c.r, c.g, c.b]})
		f.emit("table", s3.pos + (s3.n as Vector3) * 0.9, s3.yaw, {w = 1.0, d = 0.6, h = 0.45})
	for ls: Dictionary in rb.fill(order[2], 0.52, 0.5, 0.0, 2):
		f.emit("locker", ls.pos, ls.yaw, {open = false, mat = "wood"})
	var s5 := rb.slot(order[3], 1.2, 0.35)
	if not s5.is_empty():
		f.emit("shelf", s5.pos, s5.yaw, {w = 1.2, h = 1.8, d = 0.32, levels = 5, fill = "books", mat = "wood"})
	if captain:
		f.emit("rug", rb.center(), 0.0, {w = 2.2, d = 1.6, color = [0.32, 0.1, 0.08]})
	f.light(rb, "on", 1.6)
