@tool
extends RoomType
## Gym: rubber floor, weight bench, a punch bag on a chain and a mirror.


func _init() -> void:
	id = "gym"
	name = "健身房"
	color = Color(0.42, 0.44, 0.4)
	floor = &"rubber"
	surface = Kit.SURF_SOFT
	door = "open"
	portholes = false


func furnish(rb: RoomBox, f: Furnisher) -> void:
	var a := rb.a
	f.emit("floor_mat", rb.center(), 0.0, {w = a.size.x - 0.6, d = a.size.z - 0.6})
	f.emit("weight_bench", rb.center() + Vector3(-a.size.x * 0.2, 0, 0), 0.0)
	f.emit("punch_bag", rb.center() + Vector3(a.size.x * 0.25, rb.top - rb.y - 0.05, 0), 0.0)
	var order := rb.walls_by_length()
	var mr := rb.slot(order[0], 1.6, 0.05)
	if not mr.is_empty():
		f.emit("wall_panel", (mr.pos as Vector3) + Vector3(0, 1.3, 0), mr.yaw, {w = 1.6, h = 1.2, mat = "mirror"})
	f.light(rb, "on", 1.8)
