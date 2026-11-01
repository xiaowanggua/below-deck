@tool
extends RoomType
## Crew cabin: bunk on the longest wall, desk and chair, lockers, a notice board and a rug.

var trashed := false


func _init() -> void:
	id = "cabin"
	name = "船员舱"
	color = Color(0.36, 0.42, 0.52)
	floor = &"floor_paint_dry"
	wall = &"wall_paint_clean"
	surface = Kit.SURF_WOOD


func furnish(rb: RoomBox, f: Furnisher) -> void:
	var order := rb.walls_by_length()
	var s := rb.slot(order[0], 2.1, 1.0)
	if not s.is_empty():
		f.emit("bunk", s.pos, s.yaw, {tiers = 2, stripped = trashed})
	var s2 := rb.slot(order[1], 1.0, 0.55)
	if not s2.is_empty():
		f.emit("desk", s2.pos, s2.yaw, {w = 1.0, d = 0.55, lamp = false})
		var cp: Vector3 = s2.pos + (s2.n as Vector3) * 0.55
		f.emit("chair", cp, s2.yaw + 180.0 + (130.0 if trashed else f.rf(-20, 20)), {tipped = trashed})
		if not trashed:
			f.emit("desk_lamp", s2.pos + (s2.dir as Vector3) * 0.3 + Vector3(0, 0.757, 0), s2.yaw + 30.0)
	for ls: Dictionary in rb.fill(order[2], 0.52, 0.5, 0.0, 2):
		f.emit("locker", ls.pos, ls.yaw, {open = trashed or f.chance(0.3)})
	var s4 := rb.slot(order[3], 0.6, 0.3)
	if not s4.is_empty():
		f.emit("notices", s4.pos - (s4.n as Vector3) * 0.14 + Vector3(0, 1.45, 0), s4.yaw, {count = 3, w = 0.6})
	var rug := Color(0.3, 0.16, 0.11) if not trashed else Color(0.2, 0.2, 0.22)
	f.emit("rug", rb.center(), rad_to_deg(0.1), {w = 1.2, d = 1.6, color = [rug.r, rug.g, rug.b]})
	f.model("boots", rb.center() + Vector3(f.rf(-0.5, 0.5), 0, f.rf(-0.5, 0.5)), f.rf(0, 360), 0.42, 1, false)
	if f.chance(0.5):
		f.model("duffel_bag", rb.center() + Vector3(f.rf(-0.8, 0.8), 0, f.rf(-0.8, 0.8)), f.rf(0, 360), 0.8, -1, false)
	if trashed:
		f.model("bedding", rb.center() + Vector3(0.3, 0.02, -0.2), 15.0, 1.9, -1, false, Vector3(0, 0, 5))
		f.decal("decal_blood", rb.center(), Vector3(1.6, 0.4, 1.8), 140.0)
		var w: Dictionary = rb.walls[order[1]]
		f.decal("decal_scratches", (w.o as Vector3) + (w.dir as Vector3) * float(w.len) * 0.7 + Vector3(0, 1.3, 0) + (w.n as Vector3) * 0.01, Vector3(0.6, 0.2, 0.9), 0.0, w.n)
		f.cage(rb.center() + Vector3(0, rb.top - rb.y - 0.02, 0), Vector3.DOWN, 1.3, 5.0, true, "flicker")
	else:
		f.light(rb, "on", 1.6)
