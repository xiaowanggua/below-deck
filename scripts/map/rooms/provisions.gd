@tool
extends RoomType
## Provisions store: shelves of tins, sacks and a pallet of boxes.


func _init() -> void:
	id = "provisions"
	name = "食品库"
	color = Color(0.56, 0.6, 0.5)
	floor = &"floor_frost"
	wall = &"wall_frost"
	leaf = &"wall_frost"
	portholes = false


func furnish(rb: RoomBox, f: Furnisher) -> void:
	var order := rb.walls_by_length()
	for sh: Dictionary in rb.fill(order[0], 1.4, 0.45, 0.1, 3):
		f.emit("shelf", sh.pos, sh.yaw, {w = 1.4, h = 2.0, d = 0.42, levels = 5, fill = "cans", mat = "galv"})
	var s := rb.slot(order[1], 1.2, 1.0)
	if not s.is_empty():
		f.model("sack_pile", s.pos, s.yaw, 1.2, -1, true)
	var s2 := rb.slot(order[2], 1.0, 0.8)
	if not s2.is_empty():
		f.emit("pallet", s2.pos, s2.yaw)
		f.emit("box_stack", (s2.pos as Vector3) + Vector3(0, 0.15, 0), s2.yaw, {cols = 2, rows = 2, layers = 3, mat = "cardboard", bs = [0.45, 0.3, 0.35], messy = 0.2})
	f.light(rb, "on", 1.4)
