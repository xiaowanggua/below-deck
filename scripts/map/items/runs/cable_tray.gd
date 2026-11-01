@tool
extends ItemType
## Cable tray from the origin to `c` (relative), with straps up `straps` metres.


func _init() -> void:
	id = "cable_tray"
	name = "电缆桥架"
	cat = "管线"
	mount = "ceiling"
	params = {c = [2.0, 0.0, 0.0], w = 0.3, cables = 7, straps = 0.0}
	ui = [["w", "宽", 0.1, 1.0, 0.02], ["cables", "电缆数", 0, 16, 1], ["straps", "吊带高", 0.0, 3.0, 0.02]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	var bs := Basis(Vector3.UP, deg_to_rad(yaw))
	var a := pos
	var c := pos + bs * vec(p.c)
	Props.cable_tray(b, a, c, p.w, int(p.cables))
	var sh: float = p.straps
	if sh <= 0.0:
		return
	var d := c - a
	var lat := Vector3(-d.z, 0, d.x).normalized()
	var n := maxi(int(a.distance_to(c) / 1.8), 1)
	for i in n:
		var bp := a.lerp(c, (i + 0.5) / n)
		k.box(&"galv", bp + Vector3(0, sh * 0.5, 0), Vector3(0.03, sh, 0.03), Basis.IDENTITY, false)
		k.box(&"galv", bp + Vector3(0, -0.015, 0), (lat * 0.32 + d.normalized() * 0.03).abs() + Vector3(0, 0.02, 0), Basis.IDENTITY, false)


func local_box(p: Dictionary) -> AABB:
	var c := vec(p.c)
	var w: float = p.w
	return AABB(Vector3.ZERO, Vector3.ZERO).expand(c).grow(w * 0.5)
