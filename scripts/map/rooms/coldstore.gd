@tool
extends RoomType
## Cold store: frosted boxes, a shark on a hook, and freezing fog along the floor.


func _init() -> void:
	id = "coldstore"
	name = "冷库"
	color = Color(0.6, 0.7, 0.78)
	floor = &"floor_frost"
	wall = &"wall_frost"
	leaf = &"wall_frost"
	portholes = false


func furnish(rb: RoomBox, f: Furnisher) -> void:
	var order := rb.walls_by_length()
	for i in 3:
		var s := rb.slot(order[i % 4], 1.2, 0.45)
		if not s.is_empty():
			f.emit("box_stack", s.pos, s.yaw, {cols = 2, rows = 1, layers = 6, mat = "cardboard_frost", bs = [0.55, 0.25, 0.42], messy = 0.3})
	f.emit("carcass_hook", rb.center() + Vector3(0.6, rb.top - rb.y - 0.08, 0), 0.0)
	f.decal("decal_blood", rb.center() + Vector3(0.6, 0, 0), Vector3(1.2, 0.3, 1.2), 0.0, Vector3.UP, Color(1, 1, 1, 0.7))
	f.fluoro(rb.center() + Vector3(-0.5, rb.top - rb.y - 0.02, 0), true, "on", true, 1.5)
	f.emit("fog_volume", rb.center() + Vector3(0, 0.45, 0), 0.0, {size = [rb.a.size.x, 1.0, rb.a.size.z], density = 0.3, albedo = [0.85, 0.9, 0.95], falloff = 2.5, edge = 0.5})
