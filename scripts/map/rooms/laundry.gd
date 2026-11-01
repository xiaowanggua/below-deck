@tool
extends RoomType
## Laundry: washing machines, a folding table and overalls on a line.


func _init() -> void:
	id = "laundry"
	name = "洗衣房"
	color = Color(0.5, 0.56, 0.62)
	floor = &"tiles_white"
	wall = &"tiles_white"
	surface = Kit.SURF_TILE
	door = "open"


func furnish(rb: RoomBox, f: Furnisher) -> void:
	var order := rb.walls_by_length()
	for wm: Dictionary in rb.fill(order[0], 0.62, 0.62, 0.02, 4):
		f.emit("washing_machine", wm.pos, wm.yaw)
	var s := rb.slot(order[1], 1.6, 0.7)
	if not s.is_empty():
		f.emit("table", s.pos, s.yaw, {w = 1.6, d = 0.7, h = 0.9, top = "stainless", fiddle = false})
		f.emit("folded_laundry", (s.pos as Vector3) + Vector3(0, 0.9, 0), s.yaw)
	f.emit("washing_line", Vector3(rb.cx(), rb.top - 0.35, rb.cz()), 0.0, {length = rb.a.size.x - 0.2, count = 4})
	f.puddle(rb.center(), 1.0)
	f.light(rb, "on", 1.8)
