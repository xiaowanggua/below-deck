@tool
extends RoomType
## Radio room: a long desk of radio sets with a chair, equipment cabinets.


func _init() -> void:
	id = "radio"
	name = "无线电室"
	color = Color(0.4, 0.5, 0.48)
	wall = &"wall_paint_clean"


func furnish(rb: RoomBox, f: Furnisher) -> void:
	var order := rb.walls_by_length()
	var d := rb.slot(order[0], 2.4, 0.7)
	if not d.is_empty():
		f.emit("desk", d.pos, d.yaw, {w = 2.4, d = 0.7, lamp = false})
		for i in 3:
			f.emit("radio_set", (d.pos as Vector3) + (d.dir as Vector3) * (-0.8 + i * 0.8) - (d.n as Vector3) * 0.15 + Vector3(0, 0.757, 0), d.yaw)
		f.emit("office_chair", (d.pos as Vector3) + (d.n as Vector3) * 0.7, d.yaw + 180.0)
	for c: Dictionary in rb.fill(order[1], 0.6, 0.6, 0.0, 3):
		f.emit("cabinet", c.pos, c.yaw, {w = 0.58, h = 1.9, d = 0.58})
	f.light(rb, "on", 1.6)
