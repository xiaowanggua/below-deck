@tool
extends RoomType
## Washroom: a row of stalls, basins along the next wall and a shower.


func _init() -> void:
	id = "washroom"
	name = "盥洗室"
	color = Color(0.55, 0.62, 0.66)
	floor = &"tiles_white"
	wall = &"tiles_white"
	surface = Kit.SURF_TILE
	door = "open"
	portholes = false


func furnish(rb: RoomBox, f: Furnisher) -> void:
	var order := rb.walls_by_length()
	for st: Dictionary in rb.fill(order[0], 1.1, 1.2, 0.0, 3):
		f.emit("toilet", (st.pos as Vector3) - (st.n as Vector3) * 0.25, st.yaw)
		var edge: Vector3 = (st.pos as Vector3) + (st.dir as Vector3) * 0.55 - (st.n as Vector3) * 0.6
		f.emit("partition", edge + (st.n as Vector3) * 0.6, st.yaw, {length = 1.2})
	for sk: Dictionary in rb.fill(order[1], 0.7, 0.5, 0.0, 3):
		f.emit("sink", (sk.pos as Vector3) - (sk.n as Vector3) * 0.02, sk.yaw, {mirror = true, cracked = f.chance(0.3)})
	var sh := rb.slot(order[2], 1.0, 1.0)
	if not sh.is_empty():
		f.emit("shower", sh.pos, sh.yaw)
		f.puddle((sh.pos as Vector3) + (sh.n as Vector3) * 0.6, 1.0, 30.0)
	f.decal("decal_grime", rb.center(), Vector3(1.6, 0.3, 1.8))
	f.light(rb, "flicker", 1.8)
