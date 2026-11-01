@tool
extends RoomType
## Chart room: chart table with a chart on it, book shelves, a caged lamp.


func _init() -> void:
	id = "chartroom"
	name = "海图室"
	color = Color(0.5, 0.48, 0.4)
	wall = &"wall_paint_clean"


func furnish(rb: RoomBox, f: Furnisher) -> void:
	f.emit("table", rb.center(), 0.0, {w = 1.6, d = 1.0, h = 0.95, top = "wood", fiddle = true})
	f.emit("paper_sheet", rb.center() + Vector3(0, 0.968, 0), rad_to_deg(0.05), {w = 1.2, d = 0.8})
	var order := rb.walls_by_length()
	for s: Dictionary in rb.fill(order[0], 1.2, 0.35, 0.1, 2):
		f.emit("shelf", s.pos, s.yaw, {w = 1.2, h = 1.9, d = 0.32, levels = 5, fill = "books", mat = "wood"})
	f.cage(rb.center() + Vector3(0, rb.top - rb.y - 0.02, 0), Vector3.DOWN, 1.4, 6.0, true)
