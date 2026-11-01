@tool
extends RoomType
## Sick bay: two beds, one still made up and bloodied, a medicine shelf and a basin.


func _init() -> void:
	id = "sickbay"
	name = "医务室"
	color = Color(0.46, 0.62, 0.58)
	floor = &"tiles_white"
	wall = &"wall_mint"
	surface = Kit.SURF_TILE


func furnish(rb: RoomBox, f: Furnisher) -> void:
	var order := rb.walls_by_length()
	var beds := rb.fill(order[0], 1.0, 2.0, 0.6, 2)
	for i in beds.size():
		var bd: Dictionary = beds[i]
		f.emit("medical_bed", bd.pos, bd.yaw, {sheet = i == 0})
		if i == 0:
			f.decal("decal_blood", (bd.pos as Vector3) + Vector3(0, 0.97, 0), Vector3(0.7, 0.4, 0.9), 90.0, Vector3.UP, Color(1, 1, 1, 0.8))
	var s := rb.slot(order[1], 1.3, 0.35)
	if not s.is_empty():
		f.emit("shelf", s.pos, s.yaw, {w = 1.3, h = 1.9, d = 0.32, levels = 5, fill = "cans", mat = "stainless"})
	var s2 := rb.slot(order[1], 0.6, 0.5)
	if not s2.is_empty():
		f.emit("sink", s2.pos, s2.yaw, {mirror = true, cracked = false})
	f.decal("decal_blood", rb.center() + Vector3(0.4, 0, 0.3), Vector3(0.8, 0.3, 0.7), 20.0, Vector3.UP, Color(1, 1, 1, 0.7))
	f.light(rb, "buzz", 2.0)
