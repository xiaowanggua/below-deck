@tool
extends RoomType
## Workshop: work bench with vice, toolbox and pegboard, a lathe, a gas cart, drums.


func _init() -> void:
	id = "workshop"
	name = "工坊"
	color = Color(0.52, 0.45, 0.28)
	floor = &"diamond"
	door = "open"


func furnish(rb: RoomBox, f: Furnisher) -> void:
	var order := rb.walls_by_length()
	var wb := rb.slot(order[0], 2.4, 0.8)
	if not wb.is_empty():
		f.emit("table", wb.pos, wb.yaw, {w = 2.4, d = 0.8, h = 0.9, top = "wood", fiddle = false})
		f.emit("vice", (wb.pos as Vector3) + (wb.dir as Vector3) * 0.9 + (wb.n as Vector3) * 0.3 + Vector3(0, 0.92, 0), wb.yaw)
		f.model("toolbox", (wb.pos as Vector3) + Vector3(0, 0.92, 0) - (wb.dir as Vector3) * 0.6, wb.yaw + 10.0, 0.55, -1, false)
		f.emit("pegboard", (wb.pos as Vector3) - (wb.n as Vector3) * 0.38 + Vector3(0, 1.55, 0), wb.yaw, {w = 2.0, h = 0.8})
	var lt := rb.slot(order[1], 1.6, 0.7)
	if not lt.is_empty():
		f.emit("lathe", lt.pos, lt.yaw)
	var gc := rb.slot(order[2], 0.8, 0.6)
	if not gc.is_empty():
		f.model("gas_cart", gc.pos, gc.yaw, 1.4, 1, true)
	for i in 2:
		f.emit("barrel", rb.center() + Vector3(f.rf(-1, 1), 0, f.rf(-0.6, 0.6)), 0.0, {color = [0.18, 0.22, 0.26]})
	f.clutter_floor(rb, 2)
	f.light(rb, "on", 2.0)
