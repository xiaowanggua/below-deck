@tool
extends RoomType
## Cargo control room: console desks with monitors and chairs, instrument cabinets, a clock.

var ecr := false


func _init() -> void:
	id = "control"
	name = "控制室"
	color = Color(0.3, 0.5, 0.54)
	door = "open"


func furnish(rb: RoomBox, f: Furnisher) -> void:
	var order := rb.walls_by_length()
	# a regular control room keeps one desk clear of the zone console (which sits on a long wall);
	# an engine control room may have two
	var desks := 2 if ecr else 1
	for d: Dictionary in rb.fill(order[0] if not ecr else order[1], 1.8, 0.8, 0.3, desks):
		f.emit("control_desk", d.pos, d.yaw, {w = 1.8, d = 0.8, h = 0.84, monitors = 2 if ecr else 1})
		f.emit("office_chair", (d.pos as Vector3) + (d.n as Vector3) * 0.75, d.yaw + 180.0 + f.rf(-30, 30))
	for c: Dictionary in rb.fill(order[2], 0.6, 0.5, 0.0, 4):
		f.emit("cabinet", c.pos, c.yaw, {w = 0.58, h = 2.0, d = 0.5, gauge = true})
	var w: Dictionary = rb.walls[order[3]]
	f.emit("clock", (w.o as Vector3) + (w.dir as Vector3) * float(w.len) * 0.5 + Vector3(0, 2.0, 0) + (w.n as Vector3) * 0.03, rad_to_deg(atan2(w.n.x, w.n.z)))
	f.light(rb, "on", 1.8)
