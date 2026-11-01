@tool
extends RoomType
## General store: shelving on two walls, a hard hat, maybe a coil of rope.


func _init() -> void:
	id = "store"
	name = "储物间"
	color = Color(0.4, 0.46, 0.36)
	floor = &"diamond"
	door = "open"
	portholes = false


func furnish(rb: RoomBox, f: Furnisher) -> void:
	var order := rb.walls_by_length()
	for s: Dictionary in rb.fill(order[0], 1.4, 0.5, 0.1, 3):
		f.emit("shelf", s.pos, s.yaw, {w = 1.4, h = 2.0, d = 0.48, levels = 4, fill = "boxes", mat = "galv"})
	for s2: Dictionary in rb.fill(order[1], 1.4, 0.5, 0.1, 2):
		f.emit("shelf", s2.pos, s2.yaw, {w = 1.4, h = 2.0, d = 0.48, levels = 4, fill = "boxes", mat = "galv"})
	var hh := rb.slot(order[2], 0.5, 0.5)
	if not hh.is_empty():
		f.model("hard_hat", hh.pos, f.rf(0, 360), 0.3, -1, false)
	if f.chance(0.6):
		f.model("rope_coil", rb.center() + Vector3(f.rf(-0.5, 0.5), 0, f.rf(-0.5, 0.5)), f.rf(0, 360), 1.2, -1, true)
	f.light(rb, "on", 1.4)
