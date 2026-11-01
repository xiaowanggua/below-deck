@tool
extends RoomType
## Changing room: a row of lockers, oilskins on hooks, a bench and boots.


func _init() -> void:
	id = "changing"
	name = "更衣室"
	color = Color(0.44, 0.48, 0.44)
	floor = &"rubber"
	surface = Kit.SURF_SOFT


func furnish(rb: RoomBox, f: Furnisher) -> void:
	var order := rb.walls_by_length()
	for l: Dictionary in rb.fill(order[0], 0.5, 0.5, 0.0, 8):
		f.emit("locker", l.pos, l.yaw, {open = f.chance(0.25)})
	for g: Dictionary in rb.fill(order[1], 0.9, 0.3, 0.1, 3):
		f.emit("hanging_gear", (g.pos as Vector3) - (g.n as Vector3) * 0.15 + Vector3(0, 1.75, 0), g.yaw, {kind = "oilskin" if f.chance(0.6) else "survival_suit", size = 1.1})
	f.emit("bench", rb.center(), 0.0 if rb.a.size.x > rb.a.size.z else 90.0, {length = minf(maxf(rb.a.size.x, rb.a.size.z) - 1.6, 2.4), back = false})
	for i in 3:
		f.model("boots", rb.center() + Vector3(f.rf(-1, 1), 0, f.rf(-0.7, 0.7)), f.rf(0, 360), 0.42, 1, false)
	f.light(rb, "on", 1.6)
