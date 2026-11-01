@tool
extends ItemType
## Pipe along a polyline (points relative to the origin) with hangers up to the deckhead.


func _init() -> void:
	id = "pipe_run"
	name = "管线"
	cat = "管线"
	mount = "ceiling"
	params = {pts = [[0.0, 0.0, 0.0], [2.0, 0.0, 0.0]], r = 0.05, mat = "pipe_paint", ceil = -1.0, step = 1.6, flanges = true, tint = []}
	ui = [["r", "半径", 0.01, 0.8, 0.005], ["mat", "材质", ["pipe_paint", "galv", "fabric", "paint_green", "paint_grey", "metal_rusty", "stainless"]], ["ceil", "吊架到（米，<0 不吊）", -1.0, 8.0, 0.05], ["flanges", "法兰"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var bs := Basis(Vector3.UP, deg_to_rad(yaw))
	var pts := PackedVector3Array()
	for q: Array in p.pts:
		pts.append(pos + bs * vec(q))
	var tinted := (p.tint as Array).size() >= 3
	if tinted:
		b.k.push_tint(col(p.tint))
	Props.pipe_run(b, pts, p.r, StringName(p.mat), pos.y + float(p.ceil) if float(p.ceil) >= 0.0 else NAN, p.step, p.flanges)
	if tinted:
		b.k.pop_tint()


func local_box(p: Dictionary) -> AABB:
	var bb := AABB()
	var first := true
	for q: Array in p.pts:
		var v := vec(q)
		if first:
			bb = AABB(v, Vector3.ZERO)
			first = false
		else:
			bb = bb.expand(v)
	var r: float = p.r
	return bb.grow(r)
