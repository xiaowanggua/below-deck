@tool
extends ItemType
## Wall-mounted fluorescent batten: a tube and a shallow reflector at an adjustable height, with
## its own light. Mounted on a wall facing into the room.


func _init() -> void:
	id = "wall_fluoro"
	name = "壁挂日光灯"
	cat = "灯光"
	mount = "wall"
	params = {length = 1.2, h = 2.2, mode = "on", energy = 2.0, shadow = false, fill = true}
	ui = [["length", "长", 0.4, 2.4, 0.05], ["h", "高度", 1.2, 3.0, 0.05], ["mode", "状态", ["on", "dead"]],
		["energy", "亮度", 0.4, 8.0, 0.1], ["shadow", "投影"], ["fill", "补光"]]
	box = []
	handles = [["length", "x"], ["h", "y"]]


func local_box(p: Dictionary) -> AABB:
	var l := float(p.get("length", 1.2))
	var h := float(p.get("h", 2.2))
	return AABB(Vector3(-l * 0.5, h - 0.2, -0.02), Vector3(l, 0.36, 0.26))


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	var on: bool = String(p.mode) == "on"
	var l := float(p.length)
	var h := float(p.h)
	k.push_at(pos, yaw)
	# back plate and reflector hood
	k.box(&"paint_grey", Vector3(0, h + 0.02, 0.015), Vector3(l + 0.06, 0.12, 0.05), Basis.IDENTITY, true)
	k.box(&"paint_grey", Vector3(0, h + 0.085, 0.11), Vector3(l + 0.04, 0.02, 0.22), Basis(Vector3.RIGHT, 0.35), false)
	# tube and end caps
	var tube := &"fluoro" if on else &"fluoro_off"
	k.cyl(tube, Vector3(-l * 0.5 + 0.05, h - 0.055, 0.09), Vector3(l * 0.5 - 0.05, h - 0.055, 0.09), 0.032, 12, true)
	for sx: float in [-1.0, 1.0]:
		k.box(&"paint_black", Vector3(sx * (l * 0.5 - 0.03), h - 0.055, 0.09), Vector3(0.05, 0.09, 0.09), Basis.IDENTITY, false)
	k.pop()
	if not on:
		return
	var bs := Basis(Vector3.UP, deg_to_rad(yaw))
	var at := pos + bs * Vector3(0, h - 0.14, 0.32)
	var dir := (bs * Vector3(0, -0.55, 0.85)).normalized()
	b.spot(at, dir, ShipBuilder.LIGHT_COL, float(p.energy), 7.0, 72.0, bool(p.shadow))
	if p.fill:
		b.omni(pos + bs * Vector3(0, h - 0.1, 0.4), ShipBuilder.LIGHT_COL, float(p.energy) * 0.22, 3.6, false)
