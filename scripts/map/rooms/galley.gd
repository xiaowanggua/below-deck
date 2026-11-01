@tool
extends RoomType
## Galley: counter with sink, range under its hood, fridge, shelves and an island with pots.


func _init() -> void:
	id = "galley"
	name = "厨房"
	color = Color(0.62, 0.56, 0.42)
	floor = &"tiles_checker"
	wall = &"wall_paint_clean"
	surface = Kit.SURF_TILE
	door = "open"


func furnish(rb: RoomBox, f: Furnisher) -> void:
	var order := rb.walls_by_length()
	var c := rb.slot(order[0], 3.0, 0.62)
	if not c.is_empty():
		f.emit("counter", c.pos, c.yaw, {length = 3.0})
		f.emit("sink", (c.pos as Vector3) + (c.dir as Vector3) * 1.0 - (c.n as Vector3) * 0.05 + Vector3(0, 0.1, 0), c.yaw, {mirror = false})
	var st := rb.slot(order[1], 1.2, 0.7)
	if not st.is_empty():
		f.emit("stove", st.pos, st.yaw)
		f.emit("hood", (st.pos as Vector3) + Vector3(0, 2.0, 0) - (st.n as Vector3) * 0.05, st.yaw, {w = 1.2})
	var fr := rb.slot(order[1], 0.8, 0.75)
	if not fr.is_empty():
		f.emit("fridge", fr.pos, fr.yaw)
	var sh := rb.slot(order[2], 1.4, 0.35)
	if not sh.is_empty():
		f.emit("shelf", sh.pos, sh.yaw, {w = 1.4, h = 1.9, d = 0.32, levels = 5, fill = "cans", mat = "stainless"})
	f.emit("galley_island", rb.center(), 0.0, {ceil = rb.top - rb.y})
	f.decal("decal_blood", rb.center() + Vector3(0.9, 0.0, 0.6), Vector3(1.0, 0.3, 0.8), 10.0, Vector3.UP, Color(1, 1, 1, 0.6))
	f.light(rb, "buzz", 2.2)
