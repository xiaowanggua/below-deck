@tool
extends ItemType
## Console desk with a row of monitors.


func _init() -> void:
	id = "control_desk"
	name = "控制台桌"
	cat = "家具"
	tuck = "table"
	mount = "wall"
	params = {w = 1.8, d = 0.8, h = 0.84, monitors = 2}
	ui = [["w", "宽", 0.8, 4.0, 0.05], ["d", "深", 0.5, 1.2, 0.05], ["monitors", "显示器", 0, 4, 1]]
	box = ["w", 1.4, "d"]
	handles = [["w", "x"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	k.box(&"paint_grey", Vector3(0, p.h * 0.5, 0), Vector3(p.w, p.h, p.d), Basis.IDENTITY, true)
	k.pop()
	var n := int(p.monitors)
	var bs := Basis(Vector3.UP, deg_to_rad(yaw))
	for i in n:
		var x: float = (i - (n - 1) * 0.5) * minf(0.9, p.w / maxf(n, 1))
		Props.monitor(b, pos + Vector3(0, p.h + 0.02, 0) + bs * Vector3(x, 0, -0.15), yaw)
