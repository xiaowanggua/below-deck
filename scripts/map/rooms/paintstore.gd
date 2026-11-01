@tool
extends RoomType
## Paint store: shelves of tins, a cluster of drums and a rust stain.


func _init() -> void:
	id = "paintstore"
	name = "油漆间"
	color = Color(0.56, 0.32, 0.26)
	floor = &"diamond"


func furnish(rb: RoomBox, f: Furnisher) -> void:
	var order := rb.walls_by_length()
	for s: Dictionary in rb.fill(order[0], 1.2, 0.45, 0.1, 3):
		f.emit("shelf", s.pos, s.yaw, {w = 1.2, h = 2.0, d = 0.42, levels = 4, fill = "cans", mat = "galv"})
	var cols := [[0.5, 0.15, 0.1], [0.2, 0.3, 0.4], [0.2, 0.2, 0.2]]
	for i in 4:
		f.emit("barrel", rb.center() + Vector3((i % 2) * 0.62 - 0.3, 0, (i / 2) * 0.62 - 0.3), 0.0, {color = cols[i % 3]})
	f.decal("decal_rust_leak", rb.center() + Vector3(0.6, 0, 0.5), Vector3(1.0, 0.3, 1.0), 0.0, Vector3.UP, Color(1, 1, 1, 0.8))
	f.light(rb, "flicker", 1.4)
